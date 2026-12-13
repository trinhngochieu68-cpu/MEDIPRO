import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';
import nodemailer from 'nodemailer';
import { inTransaction } from './database.mjs';
import { ApiError, emailPattern, field, hashPassword, password, readBody, send } from './http.mjs';

const codeLifetime = 10 * 60_000;
const resendDelay = 60_000;
const maxAttempts = 5;

export function smtpPasswordReset(env = process.env) {
  const { SMTP_HOST, SMTP_PORT = '587', SMTP_USER, SMTP_PASS, SMTP_FROM, PASSWORD_RESET_SECRET } = env;
  const port = Number(SMTP_PORT);
  if (!SMTP_HOST || !SMTP_USER || !SMTP_PASS || !SMTP_FROM ||
      !/^[a-f0-9]{64}$/i.test(PASSWORD_RESET_SECRET ?? '') ||
      !Number.isInteger(port) || port < 1 || port > 65535) return undefined;

  const transport = nodemailer.createTransport({
    host: SMTP_HOST,
    port,
    secure: port === 465,
    requireTLS: port !== 465,
    auth: { user: SMTP_USER, pass: SMTP_PASS },
    maxRecipients: 1,
    connectionTimeout: 10_000,
    greetingTimeout: 10_000,
    socketTimeout: 20_000,
  });
  return {
    key: Buffer.from(PASSWORD_RESET_SECRET, 'hex'),
    sendCode: (email, code) => transport.sendMail({
      from: SMTP_FROM,
      to: { name: '', address: email },
      subject: 'MEDIPRO - Mã đặt lại mật khẩu',
      text: `Mã đặt lại mật khẩu MEDIPRO của bạn là ${code}. Mã có hiệu lực trong 10 phút và chỉ dùng được một lần. Nếu bạn không yêu cầu đổi mật khẩu, hãy bỏ qua email này.`,
    }),
  };
}

export function createPasswordResetRoutes(db, mail) {
  function digest(patientId, expiresAt, code) {
    return createHmac('sha256', mail.key).update(`${patientId}:${expiresAt}:${code}`).digest();
  }

  async function withAccount(email, work) {
    return inTransaction(db, async connection => {
      const [[account]] = await connection.execute(
        'SELECT id, email FROM patients WHERE email = ? FOR UPDATE', [email],
      );
      if (!account) return;
      const [[reset]] = await connection.execute(
        'SELECT code_hash, expires_at, resend_at, failed_attempts FROM patient_password_resets WHERE patient_id = ?',
        [account.id],
      );
      return work(connection, account, reset);
    });
  }

  async function requestCode(email, response) {
    const delivery = await withAccount(email, async (connection, account, reset) => {
      const now = Date.now();
      const attempts = reset?.expires_at > now ? reset.failed_attempts : 0;
      if (reset?.resend_at > now || attempts >= maxAttempts) return;

      const code = randomInt(1_000_000).toString().padStart(6, '0');
      const expiresAt = now + codeLifetime;
      const resendAt = now + resendDelay;
      const hash = digest(account.id, expiresAt, code);
      await connection.execute(
        'INSERT INTO patient_password_resets (patient_id, code_hash, expires_at, resend_at, failed_attempts) ' +
        'VALUES (?, ?, ?, ?, ?) AS incoming ON DUPLICATE KEY UPDATE code_hash = incoming.code_hash, ' +
        'expires_at = incoming.expires_at, resend_at = incoming.resend_at, failed_attempts = incoming.failed_attempts',
        [account.id, hash, expiresAt, resendAt, attempts],
      );
      return { email: account.email, code };
    });
    send(response, 202, {});
    if (delivery) {
      // SMTP latency and errors must not change the public email lookup response.
      void Promise.resolve().then(() => mail.sendCode(delivery.email, delivery.code)).catch(error => {
        console.error('Password reset email delivery failed', error.code ?? error.name);
      });
    }
  }

  async function resetPassword(body, email, response) {
    const code = field(body, 'code', 6);
    if (!/^\d{6}$/.test(code)) throw new ApiError(400, 'Mã xác nhận phải gồm 6 chữ số');
    const secret = password(body);
    if (secret.length < 8) throw new ApiError(400, 'Mật khẩu phải có ít nhất 8 ký tự');

    const changed = await withAccount(email, async (connection, { id }, reset) => {
      if (!reset || reset.expires_at <= Date.now() || reset.failed_attempts >= maxAttempts) return false;
      if (!timingSafeEqual(reset.code_hash, digest(id, reset.expires_at, code))) {
        await connection.execute(
          'UPDATE patient_password_resets SET failed_attempts = failed_attempts + 1 WHERE patient_id = ?', [id],
        );
        return false;
      }

      await connection.execute('UPDATE patients SET password_hash = ? WHERE id = ?', [await hashPassword(secret), id]);
      await connection.execute('DELETE FROM sessions WHERE patient_id = ?', [id]);
      await connection.execute('DELETE FROM patient_password_resets WHERE patient_id = ?', [id]);
      return true;
    });
    if (!changed) throw new ApiError(400, 'Mã xác nhận sai, đã hết hạn hoặc đã vượt quá số lần thử');
    send(response, 200, {});
  }

  return async (request, response, confirm = false) => {
    if (!mail) throw new ApiError(503, 'Chức năng gửi mã qua email hiện chưa được cấu hình');
    const body = await readBody(request);
    const email = field(body, 'email', 254).toLowerCase();
    if (!emailPattern.test(email)) throw new ApiError(400, 'Email không hợp lệ');
    if (confirm) await resetPassword(body, email, response);
    else await requestCode(email, response);
  };
}
