import assert from 'node:assert/strict';
import { once } from 'node:events';
import test from 'node:test';
import { setTimeout as delay } from 'node:timers/promises';
import { openClinicDatabase } from './database.mjs';
import { hashPassword } from './http.mjs';
import { createClinicServer } from './server.mjs';
import { createTestDatabase } from './test-database.mjs';

test('startup cancels overdue appointments without an incoming request', {
  skip: !process.env.MYSQL_TEST_URL && 'Configure MYSQL_TEST_URL for an isolated MySQL test database',
}, async () => {
  const fixture = await createTestDatabase();
  let db;
  let server;
  try {
    db = await openClinicDatabase(fixture.url);
    const [patient] = await db.execute(
      'INSERT INTO patients (full_name, email, phone, password_hash) VALUES (?, ?, ?, ?)',
      ['Bệnh nhân thử', 'overdue@example.test', '0912345678', await hashPassword('TestPassword')],
    );
    await db.execute(
      'INSERT INTO appointments (patient_id, doctor_id, exam_date, exam_time, reason, status) VALUES ' +
      "(?, 1, DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR) - INTERVAL 1 DAY, '08:00', 'Khám thử', 'Chờ xác nhận'), " +
      "(?, 1, DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR) - INTERVAL 1 DAY, '09:00', 'Khám thử', 'Đã xác nhận'), " +
      "(?, 1, DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR), '00:00', 'Khám thử', 'Đã xác nhận')",
      [patient.insertId, patient.insertId, patient.insertId],
    );
    server = createClinicServer(db);
    const listening = once(server, 'listening');
    server.listen(0, '127.0.0.1');
    await listening;
    let appointments;
    const deadline = Date.now() + 3_000;
    do {
      [appointments] = await db.execute('SELECT status, cancellation_reason AS reason FROM appointments ORDER BY id');
      if (appointments.slice(0, 2).every(item => item.status === 'Đã hủy')) break;
      await delay(25);
    } while (Date.now() < deadline);
    assert.deepEqual(appointments, [
      { status: 'Đã hủy', reason: 'Đã qua ngày hẹn mà chưa khám.' },
      { status: 'Đã hủy', reason: 'Đã qua ngày hẹn mà chưa khám.' },
      { status: 'Đã xác nhận', reason: null },
    ]);
  } finally {
    if (server?.listening) {
      const closed = once(server, 'close');
      server.close();
      await closed;
    }
    await db?.end();
    await fixture.close();
  }
});

test('API persists patient data, protects access, and prevents double booking', {
  skip: !process.env.MYSQL_TEST_URL && 'Configure MYSQL_TEST_URL for an isolated MySQL test database',
}, async t => {
  const fixture = await createTestDatabase();
  let server;
  let db;
  let base;
  async function start() {
    db = await openClinicDatabase(fixture.url);
    server = createClinicServer(db);
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    base = 'http://127.0.0.1:' + server.address().port;
  }
  async function stop() {
    if (!server?.listening) return;
    const closed = once(server, 'close');
    server.close();
    await closed;
    await db.end();
  }
  t.after(async () => {
    await stop();
    await fixture.close();
  });
  async function request(method, path, { body, token } = {}) {
    const headers = {};
    if (body) headers['content-type'] = 'application/json';
    if (token) headers.authorization = 'Bearer ' + token;
    const response = await fetch(base + path, {
      method,
      headers,
      body: body && JSON.stringify(body),
    });
    return { status: response.status, data: await response.json() };
  }

  const first = { fullName: 'Bệnh nhân thử', email: 'one@example.test', phone: '0912345678', password: 'TestPass-1' };
  const second = { ...first, email: 'two@example.test' };
  await start();
  assert.equal((await request('GET', '/health')).data.status, 'ok');
  assert.equal((await request('GET', '/api/snapshot')).status, 401);
  assert.equal((await request('POST', '/api/register', { body: first })).status, 201);
  assert.equal((await request('POST', '/api/register', { body: second })).status, 201);
  assert.equal((await request('POST', '/api/register', {
    body: { ...first, email: first.email.toUpperCase() },
  })).status, 409);
  assert.equal((await request('POST', '/api/login', {
    body: { email: first.email, password: 'wrong-password' },
  })).status, 401);

  const loggedIn = await request('POST', '/api/login', { body: first });
  const token = loggedIn.data.token;
  const secondToken = (await request('POST', '/api/login', { body: second })).data.token;
  assert.equal(loggedIn.data.specialties.length, 4);
  assert.equal(loggedIn.data.doctors.length, 0);
  assert.equal(loggedIn.data.patient.password, undefined);
  assert.deepEqual(loggedIn.data.appointments, []);

  const profile = await request('PATCH', '/api/profile', {
    token,
    body: { fullName: 'Tên đã cập nhật', phone: first.phone, gender: '', dateOfBirth: '1990-01-01', address: 'Hà Nội' },
  });
  assert.equal(profile.status, 200);
  const date = new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' })
    .format(new Date(Date.now() + 48 * 60 * 60 * 1000));
  const body = { doctorId: 1, date, time: '08:00', reason: 'Tái khám' };
  const path = '/api/availability?doctorId=1&date=' + date;
  assert.equal((await request('GET', path, { token })).status, 404);
  assert.equal((await request('POST', '/api/appointments', { body, token })).status, 404);
  const doctorHash = await hashPassword('DoctorTest-1');
  await db.execute(
    "INSERT INTO staff_accounts (role, doctor_id, email, password_hash) VALUES ('doctor', 1, ?, ?), ('doctor', 2, ?, ?)",
    ['doctor-one@example.test', doctorHash, 'doctor-two@example.test', doctorHash],
  );
  const updated = await request('GET', '/api/snapshot', { token });
  assert.deepEqual(updated.data.doctors.map(doctor => doctor.id), [1, 2]);
  assert.ok((await request('GET', path, { token })).data.times.includes(body.time));
  const contenders = await Promise.all([token, secondToken].map(candidate =>
    request('POST', '/api/appointments', { body, token: candidate }),
  ));
  assert.deepEqual(contenders.map(result => result.status).sort(), [201, 409]);
  const winnerIndex = contenders.findIndex(result => result.status === 201);
  const winner = [token, secondToken][winnerIndex];
  const loser = [secondToken, token][winnerIndex];
  const retry = await request('POST', '/api/appointments', { body, token: winner });
  assert.equal(retry.status, 200);
  assert.equal(retry.data.appointments.length, 1);
  assert.equal((await request('POST', '/api/appointments', {
    body: { ...body, doctorId: 2 }, token: winner,
  })).status, 409);
  assert.equal((await request('GET', path, { token: loser })).data.times.includes(body.time), false);
  assert.deepEqual((await request('GET', '/api/snapshot', { token: loser })).data.appointments, []);

  await stop();
  await start();
  const reopened = await request('GET', '/api/snapshot', { token: winner });
  assert.equal(reopened.data.appointments[0].reason, body.reason);
  const relogged = await request('POST', '/api/login', { body: first });
  assert.equal(relogged.data.patient.fullName, 'Tên đã cập nhật');
  assert.equal(relogged.data.patient.address, 'Hà Nội');
  assert.equal((await request('POST', '/api/logout', { token: winner })).status, 200);
  assert.equal((await request('GET', '/api/snapshot', { token: winner })).status, 401);

  const [[{ password_hash }]] = await db.execute('SELECT password_hash FROM patients WHERE email = ?', [first.email]);
  assert.match(password_hash, /^[a-f0-9]{32}:[a-f0-9]{128}$/);
  const [activity] = await db.execute('SELECT action FROM activity_log ORDER BY id');
  assert.deepEqual(activity.map(row => row.action), ['register', 'register', 'profile_update', 'book']);
});

test('password reset uses an expiring, single-use email code and revokes existing sessions', {
  skip: !process.env.MYSQL_TEST_URL && 'Configure MYSQL_TEST_URL for an isolated MySQL test database',
}, async t => {
  const fixture = await createTestDatabase();
  let db;
  let server;
  t.after(async () => {
    try {
      if (server?.listening) {
        const closed = once(server, 'close');
        server.close();
        await closed;
      }
      await db?.end();
    } finally {
      await fixture.close();
    }
  });
  db = await openClinicDatabase(fixture.url);
  const deliveries = [];
  server = createClinicServer(db, {
    passwordReset: {
      key: Buffer.alloc(32),
      sendCode: async (email, code) => deliveries.push({ email, code }),
    },
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = 'http://127.0.0.1:' + server.address().port;
  async function post(path, body) {
    const response = await fetch(base + '/api/' + path, {
      method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body),
    });
    return { status: response.status, data: await response.json() };
  }

  const account = { fullName: 'Bệnh nhân thử', email: 'reset@example.test', phone: '0912345678', password: 'Previous-Password' };
  const newPassword = 'New-Password';
  const send = email => post('password-reset/request', { email });
  const confirm = code => post('password-reset/confirm', { email: account.email, code, password: newPassword });
  assert.equal((await post('register', account)).status, 201);
  const { data: { token } } = await post('login', account);
  assert.ok(token);
  const unknown = await send('unknown@example.test');
  assert.deepEqual(unknown, { status: 202, data: {} });
  assert.equal(deliveries.length, 0);
  assert.deepEqual(await send(account.email.toUpperCase()), unknown);
  assert.deepEqual(await send(account.email), unknown);
  assert.equal(deliveries.length, 1);
  const [first] = deliveries;
  assert.equal(first.email, account.email);
  assert.match(first.code, /^\d{6}$/);

  await db.execute('UPDATE patient_password_resets SET expires_at = 0, resend_at = 0');
  assert.equal((await confirm(first.code)).status, 400);
  await send(account.email);
  const second = deliveries[1].code;
  const wrong = second === '000000' ? '000001' : '000000';
  for (let tries = 0; tries < 5; tries++) {
    assert.equal((await confirm(wrong)).status, 400);
  }
  assert.equal((await confirm(second)).status, 400);
  await db.execute('UPDATE patient_password_resets SET expires_at = 0, resend_at = 0');
  await send(account.email);
  const third = deliveries[2].code;
  const results = await Promise.all([confirm(third), confirm(third)]);
  assert.deepEqual(results.map(result => result.status).sort(), [200, 400]);
  assert.equal((await fetch(base + '/api/snapshot', { headers: { authorization: 'Bearer ' + token } })).status, 401);
  assert.equal((await post('login', account)).status, 401);
  assert.equal((await post('login', { ...account, password: newPassword })).status, 200);
});
