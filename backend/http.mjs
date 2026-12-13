import { createHash, randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';

const deriveKey = promisify(scrypt);
export const emailPattern = /^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$/;

export class ApiError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export function field(body, name, maxLength, required = true) {
  const value = typeof body[name] === 'string' ? body[name].trim() : null;
  if (value === null || (required && !value) || value.length > maxLength) {
    throw new ApiError(400, 'Thông tin nhập không hợp lệ');
  }
  return value;
}

export function password(body) {
  if (typeof body.password !== 'string' || !body.password.trim() || body.password.length > 128) {
    throw new ApiError(400, 'Mật khẩu không hợp lệ');
  }
  return body.password;
}

export async function readBody(request) {
  let size = 0;
  const chunks = [];
  for await (const chunk of request.iterator({ destroyOnReturn: false })) {
    size += chunk.length;
    if (size > 16_384) {
      request.resume();
      throw new ApiError(413, 'Dữ liệu gửi lên quá lớn');
    }
    chunks.push(chunk);
  }
  try {
    const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (body && typeof body === 'object' && !Array.isArray(body)) return body;
  } catch {
    // Both malformed JSON and a non-object payload get the same response.
  }
  throw new ApiError(400, 'Dữ liệu gửi lên không hợp lệ');
}

export function send(response, status, body) {
  response.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  response.end(JSON.stringify(body));
}

export function hashToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

export async function hashPassword(secret) {
  const salt = randomBytes(16).toString('hex');
  const key = await deriveKey(secret, salt, 64);
  return salt + ':' + key.toString('hex');
}

export async function matchesPassword(secret, hash) {
  const [salt, expected] = hash?.split(':') ?? ['0'.repeat(32), '0'.repeat(128)];
  const key = await deriveKey(secret, salt, 64);
  return timingSafeEqual(key, Buffer.from(expected, 'hex')) && Boolean(hash);
}
