import { randomBytes } from 'node:crypto';
import { once } from 'node:events';
import mysql from 'mysql2/promise';
import { mysqlOptions, openClinicDatabase } from './database.mjs';
import { hashPassword } from './http.mjs';
import { createClinicServer } from './server.mjs';

export async function createTestDatabase() {
  const adminUrl = new URL(process.env.MYSQL_TEST_URL);
  const name = 'medipro_test_' + randomBytes(8).toString('hex');
  const admin = await mysql.createConnection({ ...mysqlOptions(adminUrl), database: undefined });
  try {
    await admin.query('CREATE DATABASE ' + name + ' CHARACTER SET utf8mb4');
  } catch (error) {
    await admin.end();
    throw error;
  }
  const databaseUrl = new URL(adminUrl);
  databaseUrl.pathname = '/' + name;
  return {
    url: databaseUrl,
    async close() {
      try {
        await admin.query('DROP DATABASE ' + name);
      } finally {
        await admin.end();
      }
    },
  };
}

if (import.meta.main) {
  const fixture = await createTestDatabase();
  try {
    const db = await openClinicDatabase(fixture.url);
    try {
      await db.execute(
        "INSERT INTO staff_accounts (role, doctor_id, email, password_hash) VALUES ('doctor', 1, ?, ?)",
        ['doctor@example.test', await hashPassword(randomBytes(24).toString('hex'))],
      );
      const server = createClinicServer(db);
      const listening = once(server, 'listening');
      server.listen(0, '127.0.0.1');
      await listening;
      console.log('Clinic API: http://127.0.0.1:' + server.address().port);
      const closedInput = once(process.stdin, 'end');
      process.stdin.resume();
      await closedInput;
      const closed = once(server, 'close');
      server.close();
      await closed;
    } finally {
      await db.end();
    }
  } finally {
    await fixture.close();
  }
}
