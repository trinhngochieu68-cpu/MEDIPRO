import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';
import { openClinicDatabase } from './database.mjs';

const tables = {
  specialties: ['id', 'name'],
  doctors: ['id', 'specialty_id', 'full_name', 'degree', 'experience', 'hospital', 'rating', 'image'],
  patients: ['id', 'full_name', 'email', 'phone', 'password_hash', 'gender', 'date_of_birth', 'address'],
  sessions: ['token_hash', 'patient_id', 'expires_at'],
  appointments: ['id', 'patient_id', 'doctor_id', 'exam_date', 'exam_time', 'reason', 'status'],
  activity_log: ['id', 'patient_id', 'action', 'appointment_id', 'created_at'],
};

export async function importSqlite(file, url = process.env.MYSQL_URL) {
  const source = new DatabaseSync(file, { readOnly: true });
  try {
    source.exec('BEGIN');
    const pool = await openClinicDatabase(url, { seed: false });
    try {
      const destination = await pool.getConnection();
      try {
        await destination.beginTransaction();
        const [[marker]] = await destination.execute(
          "SELECT name FROM clinic_metadata WHERE name = 'sqlite_import_v1'",
        );
        if (marker) {
          await destination.rollback();
          return null;
        }
        await destination.execute("INSERT INTO clinic_metadata (name) VALUES ('catalog_seeded')");
        await destination.query('SET @clinic_import = 1');
        const counts = {};
        for (const [table, columns] of Object.entries(tables)) {
          const [[{ total }]] = await destination.query('SELECT COUNT(*) AS total FROM ' + table);
          if (Number(total) !== 0) throw new Error('Cơ sở dữ liệu MySQL đích phải trống');
          const names = columns.join(', ');
          const placeholders = columns.map(() => '?').join(', ');
          const insert = 'INSERT INTO ' + table + ' (' + names + ') VALUES (' + placeholders + ')';
          counts[table] = 0;
          for (const row of source.prepare('SELECT ' + names + ' FROM ' + table).iterate()) {
            if (table === 'patients' && row.date_of_birth === '') row.date_of_birth = null;
            await destination.execute(insert, columns.map(column => row[column]));
            counts[table]++;
          }
        }
        await destination.execute("INSERT INTO clinic_metadata (name) VALUES ('sqlite_import_v1')");
        await destination.commit();
        return counts;
      } catch (error) {
        await destination.rollback();
        if (error.code === 'ER_DUP_ENTRY') {
          throw new Error('Hãy chọn cơ sở dữ liệu MySQL mới và nhập SQLite trước khi chạy API.', {
            cause: error,
          });
        }
        throw error;
      } finally {
        destination.release();
      }
    } finally {
      await pool.end();
    }
  } finally {
    source.close();
  }
}

if (import.meta.main) {
  try {
    const file = process.argv[2] ?? fileURLToPath(new URL('./data/clinic.sqlite', import.meta.url));
    const counts = await importSqlite(file);
    if (counts) console.table(counts);
    else console.log('Dữ liệu SQLite đã được nhập trước đó.');
  } catch (error) {
    console.error('Không nhập được SQLite:', error.code ?? error.message);
    process.exitCode = 1;
  }
}
