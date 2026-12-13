import { randomBytes } from 'node:crypto';
import { inTransaction, openClinicDatabase } from './database.mjs';
import { emailPattern, hashPassword } from './http.mjs';

const email = process.argv[2]?.trim().toLowerCase();
const reset = process.argv[3] === '--reset';
if (!email || email.length > 254 || !emailPattern.test(email)) {
  throw new Error('Sử dụng: node --env-file=backend/.env backend/create-admin.mjs email [--reset]');
}
const password = randomBytes(21).toString('base64url');
const db = await openClinicDatabase();
try {
  const hash = await hashPassword(password);
  await inTransaction(db, async connection => {
    const [[account]] = await connection.execute(
      'SELECT id, role FROM staff_accounts WHERE email = ? FOR UPDATE', [email],
    );
    if (!account) {
      await connection.execute(
        "INSERT INTO staff_accounts (role, email, password_hash) VALUES ('admin', ?, ?)", [email, hash],
      );
    } else {
      if (!reset || account.role !== 'admin') throw new Error('Email đã có tài khoản.');
      await connection.execute('UPDATE staff_accounts SET password_hash = ? WHERE id = ?', [hash, account.id]);
      await connection.execute('DELETE FROM staff_sessions WHERE staff_id = ?', [account.id]);
    }
  });
  console.log('Email: ' + email);
  console.log('Mật khẩu: ' + password);
} finally {
  await db.end();
}
