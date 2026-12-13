import { readFileSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import mysql from 'mysql2/promise';

export function mysqlOptions(url) {
  if (!url) throw new Error('Cần cấu hình MYSQL_URL');
  const address = new URL(url);
  if (address.protocol !== 'mysql:' || !address.username || !address.hostname) {
    throw new Error('MYSQL_URL phải có dạng mysql://user:password@host:port/database');
  }
  return {
    host: address.hostname,
    port: Number(address.port || 3306),
    user: decodeURIComponent(address.username),
    password: decodeURIComponent(address.password),
    database: decodeURIComponent(address.pathname.slice(1)),
    charset: 'utf8mb4',
    dateStrings: true,
    ...(process.env.MYSQL_CA_FILE && {
      ssl: { ca: readFileSync(process.env.MYSQL_CA_FILE), verifyIdentity: true },
    }),
    ...(process.env.MYSQL_SERVER_PUBLIC_KEY && {
      serverPublicKey: readFileSync(process.env.MYSQL_SERVER_PUBLIC_KEY, 'utf8'),
    }),
  };
}

export async function runSqlFile(connection, file) {
  const sql = await readFile(new URL(file, import.meta.url), 'utf8');
  for (const statement of sql.split(';').map(part => part.trim()).filter(Boolean)) {
    await connection.query(statement);
  }
}

export async function inTransaction(pool, work) {
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    const value = await work(connection);
    await connection.commit();
    return value;
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}

async function migrateStaff(pool, database) {
  const connection = await pool.getConnection();
  const lockName = 'medipro:staff:' + database.slice(0, 45);
  try {
    const [[{ locked }]] = await connection.execute('SELECT GET_LOCK(?, 15) AS locked', [lockName]);
    if (!locked) throw new Error('Không lấy được khóa nâng cấp MySQL');
    const [[positionColumn]] = await connection.query("SHOW COLUMNS FROM doctors LIKE 'position'");
    if (!positionColumn) {
      await connection.query("ALTER TABLE doctors ADD position ENUM('doctor', 'nurse', 'nursing_staff') NOT NULL DEFAULT 'doctor'");
    }
    const [[appointmentPatient]] = await connection.execute(
      "SELECT IS_NULLABLE AS nullable FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'appointments' AND column_name = 'patient_id'",
    );
    if (appointmentPatient?.nullable === 'NO') {
      await connection.query('ALTER TABLE appointments MODIFY patient_id INT UNSIGNED NULL');
    }
    const [[expirationIndex]] = await connection.query("SHOW INDEX FROM appointments WHERE Key_name = 'appointment_expiration'");
    if (!expirationIndex) {
      await connection.query('ALTER TABLE appointments ADD INDEX appointment_expiration (status, exam_date)');
    }
    const [[applied]] = await connection.execute(
      "SELECT 1 FROM clinic_metadata WHERE name = 'staff_portal_v1'",
    );
    if (applied) {
      const [[lockColumn]] = await connection.execute(
        "SELECT 1 FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'staff_accounts' AND column_name = 'locked_at'",
      );
      if (!lockColumn) await connection.query('ALTER TABLE staff_accounts ADD locked_at DATETIME DEFAULT NULL');
      return;
    }

    for (const table of ['specialties', 'doctors']) {
      const [[column]] = await connection.execute(
        "SELECT 1 FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = 'active'",
        [table],
      );
      if (!column) await connection.query('ALTER TABLE ' + table + ' ADD active BOOLEAN NOT NULL DEFAULT TRUE');
    }
    const [[column]] = await connection.execute(
      "SELECT 1 FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'appointments' AND column_name = 'slot_active'",
    );
    if (!column) {
      await connection.query(
        "ALTER TABLE appointments ADD cancellation_reason VARCHAR(500), " +
        "ADD slot_active TINYINT GENERATED ALWAYS AS (CASE WHEN status = 'Đã hủy' THEN NULL ELSE 1 END) VIRTUAL, " +
        'ADD UNIQUE KEY active_doctor_slot (doctor_id, exam_date, exam_time, slot_active), ' +
        'ADD UNIQUE KEY active_patient_slot (patient_id, exam_date, exam_time, slot_active)',
      );
    }
    const [legacyIndexes] = await connection.query(
      "SHOW INDEX FROM appointments WHERE Key_name IN ('doctor_id', 'patient_id') AND Seq_in_index = 1 AND Non_unique = 0",
    );
    for (const { Key_name: name } of legacyIndexes) {
      await connection.query('ALTER TABLE appointments DROP INDEX ' + connection.escapeId(name));
    }
    await runSqlFile(connection, './staff-schema.sql');
    await connection.execute("INSERT INTO clinic_metadata (name) VALUES ('staff_portal_v1')");
  } finally {
    try {
      await connection.execute('SELECT RELEASE_LOCK(?)', [lockName]);
    } finally {
      connection.release();
    }
  }
}

export async function openClinicDatabase(url = process.env.MYSQL_URL, { seed = true } = {}) {
  const options = mysqlOptions(url);
  if (!options.database) throw new Error('Cần tên cơ sở dữ liệu trong MYSQL_URL');
  const pool = mysql.createPool({ ...options, connectionLimit: 8, connectTimeout: 5000 });
  try {
    await runSqlFile(pool, './schema.sql');
    await migrateStaff(pool, options.database);
    if (seed) {
      const connection = await pool.getConnection();
      try {
        await connection.beginTransaction();
        await connection.execute("INSERT INTO clinic_metadata (name) VALUES ('catalog_seeded')");
        await runSqlFile(connection, './seed.sql');
        await connection.commit();
      } catch (error) {
        await connection.rollback();
        if (error.code !== 'ER_DUP_ENTRY') throw error;
        const [rows] = await connection.execute(
          "SELECT name FROM clinic_metadata WHERE name = 'catalog_seeded'",
        );
        if (!rows.length) throw error;
      } finally {
        connection.release();
      }
    }
    return pool;
  } catch (error) {
    await pool.end();
    throw error;
  }
}
