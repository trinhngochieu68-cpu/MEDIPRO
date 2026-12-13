import assert from 'node:assert/strict';
import { once } from 'node:events';
import test from 'node:test';
import { openClinicDatabase } from './database.mjs';
import { hashPassword } from './http.mjs';
import { createClinicServer } from './server.mjs';
import { createTestDatabase } from './test-database.mjs';

test('Staff roles manage the catalog and only assigned doctors can transition bookings', {
  skip: !process.env.MYSQL_TEST_URL && 'Configure MYSQL_TEST_URL for an isolated MySQL test database',
}, async t => {
  const fixture = await createTestDatabase();
  t.after(() => fixture.close());
  const initialDb = await openClinicDatabase(fixture.url);
  try {
    await initialDb.query('ALTER TABLE staff_accounts DROP COLUMN locked_at');
    await initialDb.query('ALTER TABLE doctors DROP COLUMN position');
    await initialDb.query('ALTER TABLE appointments MODIFY patient_id INT UNSIGNED NOT NULL');
    await initialDb.query('DROP TABLE medical_records');
  } finally {
    await initialDb.end();
  }
  const db = await openClinicDatabase(fixture.url);
  const server = createClinicServer(db);
  t.after(async () => {
    if (server.listening) {
      const closed = once(server, 'close');
      server.close();
      await closed;
    }
    await db.end();
  });
  const listening = once(server, 'listening');
  server.listen(0, '127.0.0.1');
  await listening;
  const origin = 'http://127.0.0.1:' + server.address().port;
  const password = 'StaffTest-1';
  const adminEmail = 'admin@example.test';
  await db.execute("INSERT INTO staff_accounts (role, email, password_hash) VALUES ('admin', ?, ?)",
    [adminEmail, await hashPassword(password)]);

  async function request(method, path, { body, cookie, token, requestOrigin } = {}) {
    const headers = {};
    if (body) headers['Content-Type'] = 'application/json';
    if (cookie) headers.Cookie = cookie;
    if (token) headers.Authorization = 'Bearer ' + token;
    if (requestOrigin) headers.Origin = requestOrigin;
    const response = await fetch(origin + path, { method, headers, body: body && JSON.stringify(body) });
    const contentType = response.headers.get('content-type');
    return {
      status: response.status,
      data: contentType.startsWith('application/json') ? await response.json() : await response.text(),
      cookie: response.headers.get('set-cookie'),
    };
  }

  const staff = '/api/staff/';
  async function authenticate(email) {
    const result = await request('POST', staff + 'login', { body: { email, password }, requestOrigin: origin });
    assert.equal(result.status, 200, JSON.stringify(result.data));
    assert.match(result.cookie, /HttpOnly; SameSite=Strict/);
    return result.cookie.split(';')[0];
  }

  assert.match((await request('GET', '/staff/')).data, /Cổng nhân viên/);
  assert.equal((await request('GET', staff + 'catalog')).status, 401);
  assert.equal((await request('POST', staff + 'login', {
    body: { email: adminEmail, password }, requestOrigin: 'https://other.example.test',
  })).status, 403);

  const admin = await authenticate(adminEmail);
  assert.equal((await request('GET', staff + 'appointments', { cookie: admin })).status, 403);
  const department = await request('POST', staff + 'departments', { cookie: admin, body: { name: 'Khoa thử' } });
  assert.equal(department.status, 201);
  const departmentId = department.data.id;
  assert.equal((await request('PATCH', staff + 'departments/' + departmentId, {
    cookie: admin, body: { name: 'Khoa Nội' },
  })).status, 200);

  const doctorData = { departmentId, degree: 'Thạc sĩ', experience: '', hospital: 'MEDIPRO', password };
  const nurseData = { ...doctorData, fullName: 'Y tá thử', position: 'nurse', email: 'nurse@example.test' };
  assert.equal((await request('POST', staff + 'doctors', { cookie: admin, body: { ...nurseData, position: 'unknown' } })).status, 400);
  const nurse = await request('POST', staff + 'doctors', { cookie: admin, body: nurseData });
  assert.equal(nurse.status, 201);
  const nursingStaff = await request('POST', staff + 'doctors', {
    cookie: admin, body: { departmentId, fullName: 'Điều dưỡng thử', position: 'nursing_staff', hospital: 'MEDIPRO' },
  });
  assert.equal(nursingStaff.status, 201);
  const doctorEmail = 'doctor@example.test';
  const doctor = await request('POST', staff + 'doctors', {
    cookie: admin, body: { ...doctorData, fullName: 'Bác sĩ thử', email: doctorEmail },
  });
  assert.equal(doctor.status, 201);
  const doctorId = doctor.data.id;
  const otherEmail = 'other@example.test';
  const doctorWithoutAccount = { departmentId, fullName: 'Bác sĩ khác', hospital: 'MEDIPRO' };
  for (const credentials of [{ email: otherEmail }, { password }]) {
    assert.equal((await request('POST', staff + 'doctors', {
      cookie: admin, body: { ...doctorWithoutAccount, ...credentials },
    })).status, 400);
  }
  const other = await request('POST', staff + 'doctors', { cookie: admin, body: doctorWithoutAccount });
  assert.equal(other.status, 201);
  const { data: onboardingCatalog } = await request('GET', staff + 'catalog', { cookie: admin });
  assert.equal(onboardingCatalog.doctors.find(item => item.id === 1).position, 'doctor');
  assert.equal(onboardingCatalog.doctors.find(item => item.id === nurse.data.id).position, 'nurse');
  assert.equal(onboardingCatalog.doctors.find(item => item.id === nursingStaff.data.id).position, 'nursing_staff');
  const newProfiles = onboardingCatalog.doctors.filter(item => item.fullName === doctorWithoutAccount.fullName);
  assert.equal(newProfiles.length, 1);
  assert.equal(newProfiles[0].email, null);
  assert.equal((await request('PATCH', staff + 'doctors/' + doctorId, {
    cookie: admin, body: { ...doctorData, password: '', fullName: 'Bác sĩ Nội', email: doctorEmail },
  })).status, 200);
  assert.equal((await request('DELETE', staff + 'departments/' + departmentId, { cookie: admin })).status, 409);
  let doc = await authenticate(doctorEmail);
  assert.equal((await request('GET', staff + 'catalog', { cookie: doc })).status, 403);
  assert.equal((await request('DELETE', staff + 'doctors/' + doctorId, { cookie: doc })).status, 403);

  const patient = { fullName: 'Bệnh nhân thử', email: 'patient@example.test', password, phone: '0901234567' };
  assert.equal((await request('POST', '/api/register', { body: patient })).status, 201);
  const auth = await request('POST', '/api/login', { body: patient });
  assert.equal(auth.status, 200);
  assert.ok(auth.data.specialties.includes('Khoa Nội'));
  assert.ok(auth.data.doctors.some(item => item.fullName === 'Bác sĩ Nội'));
  assert.ok(!auth.data.doctors.some(item => item.id === other.data.id));
  const token = auth.data.token;
  const provisioned = await request('PATCH', staff + 'doctors/' + other.data.id, {
    cookie: admin, body: { ...doctorWithoutAccount, email: otherEmail, password },
  });
  assert.equal(provisioned.status, 200);
  const refreshed = await request('GET', '/api/snapshot', { token });
  assert.ok(refreshed.data.doctors.some(item => item.id === other.data.id));
  const outsider = await authenticate(otherEmail);
  assert.equal((await request('GET', staff + 'catalog', { token })).status, 401);
  const date = new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' }).format(new Date(Date.now() + 172800000));
  const booking = { doctorId, date, time: '08:00', reason: 'Khám thử' };
  for (const [id, position] of [[nurse.data.id, 'nurse'], [nursingStaff.data.id, 'nursing_staff']]) {
    assert.equal(refreshed.data.doctors.find(item => item.id === id).position, position);
    const availability = '/api/availability?doctorId=' + id + '&date=' + date;
    assert.equal((await request('GET', availability, { token })).status, 404);
    assert.equal((await request('POST', '/api/appointments', { token, body: { ...booking, doctorId: id } })).status, 404);
  }
  const nursePath = staff + 'doctors/' + nurse.data.id;
  assert.equal((await request('PATCH', nursePath, {
    cookie: admin, body: { ...nurseData, position: 'nursing_staff', password: '' },
  })).status, 200);
  assert.equal((await request('PATCH', nursePath, {
    cookie: admin, body: { departmentId, fullName: nurseData.fullName, email: nurseData.email, hospital: 'MEDIPRO' },
  })).status, 200);
  const { data: updatedStaff } = await request('GET', '/api/snapshot', { token });
  assert.equal(updatedStaff.doctors.find(item => item.id === nurse.data.id).position, 'nursing_staff');
  const removable = { ...patient, email: 'remove@example.test' };
  assert.equal((await request('POST', '/api/register', { body: removable })).status, 201);
  const { data: removableLogin } = await request('POST', '/api/login', { body: removable });
  const removableId = removableLogin.patient.id;
  const patientPath = staff + 'patients/' + removableId;
  assert.equal((await request('GET', staff + 'patients', { cookie: doc })).status, 403);
  assert.equal((await request('GET', patientPath, { cookie: doc })).status, 403);
  assert.equal((await request('GET', patientPath, { token: removableLogin.token })).status, 401);
  assert.equal((await request('DELETE', patientPath, { cookie: doc })).status, 403);
  const { data: directory } = await request('GET', staff + 'patients', { cookie: admin });
  assert.deepEqual(directory.patients.find(item => item.id === removableId), {
    id: removableId, fullName: removable.fullName, email: removable.email, phone: removable.phone,
  });
  assert.equal((await request('PATCH', patientPath, { cookie: admin,
    body: { fullName: 'Đã đổi tên', phone: removable.phone },
  })).status, 403);
  assert.equal((await request('GET', '/api/snapshot', { token: removableLogin.token })).data.patient.fullName, removable.fullName);
  assert.equal((await request('PATCH', '/api/profile', { token: removableLogin.token,
    body: { fullName: 'Đã đổi tên', phone: removable.phone, gender: 'Nữ', dateOfBirth: '1990-04-12', address: 'Địa chỉ thử' },
  })).status, 200);
  const detail = await request('GET', patientPath, { cookie: admin });
  assert.equal(detail.status, 200);
  assert.deepEqual(detail.data.patient, {
    id: removableId, fullName: 'Đã đổi tên', email: removable.email, phone: removable.phone,
    gender: 'Nữ', dateOfBirth: '1990-04-12', address: 'Địa chỉ thử',
  });
  const otherBooking = { ...booking, doctorId: other.data.id, reason: 'Nội dung nhận dạng' };
  assert.equal((await request('POST', '/api/appointments', { token: removableLogin.token, body: otherBooking })).status, 201);
  await db.execute(
    "INSERT INTO appointments (patient_id, doctor_id, exam_date, exam_time, reason, status) VALUES (?, ?, DATE_SUB(CURDATE(), INTERVAL 5 DAY), '08:00', ?, 'Đã xác nhận')",
    [removableId, other.data.id, otherBooking.reason],
  );
  await db.execute(
    'INSERT INTO patient_password_resets (patient_id, code_hash, expires_at, resend_at) VALUES (?, ?, ?, ?)',
    [removableId, Buffer.alloc(32), Date.now() + 60_000, Date.now()],
  );
  assert.equal((await request('DELETE', patientPath, { cookie: admin })).status, 200);
  assert.equal((await request('GET', patientPath, { cookie: admin })).status, 404);
  assert.equal((await request('DELETE', patientPath, { cookie: admin })).status, 404);
  assert.equal((await request('GET', '/api/snapshot', { token: removableLogin.token })).status, 401);
  assert.equal((await request('POST', '/api/login', { body: removable })).status, 401);
  const [[removed]] = await db.execute(
    'SELECT (SELECT COUNT(*) FROM patients WHERE id = ?) AS accounts, ' +
    '(SELECT COUNT(*) FROM patient_password_resets WHERE patient_id = ?) AS resets, ' +
    '(SELECT COUNT(*) FROM activity_log WHERE patient_id = ?) AS activity, ' +
    "(SELECT COUNT(*) FROM staff_activity WHERE action = 'patient_delete' AND target_id = ?) AS audit",
    [removableId, removableId, removableId, removableId],
  );
  assert.deepEqual(removed, { accounts: 0, resets: 0, activity: 0, audit: 1 });
  const { data: anonymized } = await request('GET', staff + 'appointments', { cookie: outsider });
  assert.deepEqual(anonymized.appointments.map(item => [item.patientName, item.reason, item.status]), [
    ['Tài khoản đã xóa', '', 'Đã hủy'], ['Tài khoản đã xóa', '', 'Đã xác nhận'],
  ]);
  const freed = await request('GET', '/api/availability?doctorId=' + other.data.id + '&date=' + date, { token });
  assert.ok(freed.data.times.includes(otherBooking.time));

  const booked = await request('POST', '/api/appointments', { token, body: booking });
  assert.equal(booked.status, 201);
  const id = booked.data.appointments[0].id;
  const path = staff + 'appointments/' + id;
  const listed = await request('GET', staff + 'appointments', { cookie: doc });
  assert.equal(listed.status, 200);
  assert.equal(listed.data.appointments[0].id, id);
  assert.ok(!(await request('GET', staff + 'appointments', { cookie: outsider })).data.appointments.some(item => item.id === id));
  assert.equal((await request('PATCH', path, { cookie: outsider, body: { action: 'confirm' } })).status, 404);
  assert.equal((await request('PATCH', path, { cookie: admin, body: { action: 'confirm' } })).status, 403);
  assert.equal((await request('DELETE', staff + 'doctors/' + doctorId, { cookie: admin })).status, 409);

  const accessPath = staff + 'doctors/' + doctorId + '/access';
  const lock = { locked: true };
  assert.equal((await request('PATCH', accessPath, { cookie: doc, body: lock })).status, 403);
  assert.equal((await request('PATCH', accessPath, { cookie: admin, body: { locked: 'true' } })).status, 400);
  assert.equal((await request('PATCH', accessPath, { cookie: admin, body: lock })).status, 200);
  const { data: catalog } = await request('GET', staff + 'catalog', { cookie: admin });
  assert.equal(catalog.doctors.find(doctor => doctor.id === doctorId).accountLocked, 1);
  assert.equal((await request('GET', staff + 'session', { cookie: doc })).status, 401);
  assert.equal((await request('POST', staff + 'login', { body: { email: doctorEmail, password } })).status, 401);
  const lockedSnapshot = (await request('GET', '/api/snapshot', { token })).data;
  assert.ok(lockedSnapshot.doctors.some(doctor => doctor.id === doctorId));
  assert.equal(lockedSnapshot.appointments[0].id, id);
  assert.equal((await request('PATCH', accessPath, { cookie: admin, body: { locked: false } })).status, 200);
  assert.equal((await request('GET', staff + 'session', { cookie: doc })).status, 401);
  doc = await authenticate(doctorEmail);

  assert.equal((await request('PATCH', path, { cookie: doc, body: { action: 'confirm' } })).status, 200);
  assert.equal((await request('GET', '/api/snapshot', { token })).data.appointments[0].status, 'Đã xác nhận');
  const notes = { symptoms: 'Ghi nhận khi khám', diagnosis: 'Chẩn đoán thử', carePlan: 'Hẹn theo dõi' };
  const examinations = staff + 'examinations';
  assert.equal((await request('GET', examinations, { cookie: admin })).status, 403);
  const { data: queue } = await request('GET', examinations, { cookie: doc });
  assert.deepEqual(queue.examinations.map(item => [item.id, item.date]), [[id, date]]);
  const noShow = { action: 'no_show' };
  assert.equal((await request('PATCH', path, { cookie: doc, body: noShow })).status, 409);
  assert.equal((await request('PUT', '/api/appointments/' + id + '/rating', { token, body: { stars: 4 } })).status, 409);
  assert.equal((await request('PATCH', path, { cookie: doc, body: { action: 'cancel', reason: ' ' } })).status, 400);
  const reason = 'Bác sĩ thay đổi ca trực';
  assert.equal((await request('PATCH', path, { cookie: doc, body: { action: 'cancel', reason } })).status, 200);
  const snapshot = await request('GET', '/api/snapshot', { token });
  assert.equal(snapshot.data.appointments[0].status, 'Đã hủy');
  assert.equal(snapshot.data.appointments[0].cancellationReason, reason);
  const times = await request('GET', '/api/availability?doctorId=' + doctorId + '&date=' + date, { token });
  assert.ok(times.data.times.includes('08:00'));
  const rebooked = await request('POST', '/api/appointments', { token, body: booking });
  assert.equal(rebooked.status, 201);
  const newId = rebooked.data.appointments.find(item => item.id !== id).id;
  assert.equal((await request('PATCH', staff + 'appointments/' + newId, {
    cookie: doc, body: { action: 'cancel', reason },
  })).status, 200);
  const [visit] = await db.execute(
    "INSERT INTO appointments (patient_id, doctor_id, exam_date, exam_time, reason, status) " +
    "VALUES (?, ?, DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR) - INTERVAL 1 DAY, '23:59:59', 'Khám thử', 'Đã xác nhận')",
    [auth.data.patient.id, doctorId],
  );
  const visitPath = staff + 'appointments/' + visit.insertId;
  const recordPath = visitPath + '/medical-record';
  assert.equal((await request('POST', recordPath, { cookie: doc, body: notes })).status, 409);
  assert.deepEqual((await request('GET', examinations, { cookie: doc })).data.examinations, []);
  const { data: expiredPatientSnapshot } = await request('GET', '/api/snapshot', { token });
  const expiredVisit = expiredPatientSnapshot.appointments.find(item => item.id === visit.insertId);
  assert.equal(expiredVisit.status, 'Đã hủy');
  assert.equal(expiredVisit.cancellationReason, 'Đã qua ngày hẹn mà chưa khám.');
  await db.execute("UPDATE appointments SET exam_date = DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR), status = 'Chờ xác nhận', cancellation_reason = NULL WHERE id = ?", [visit.insertId]);
  assert.deepEqual((await request('GET', examinations, { cookie: doc })).data.examinations, []);
  assert.equal((await request('POST', recordPath, { cookie: doc, body: notes })).status, 409);
  await db.execute("UPDATE appointments SET status = 'Đã xác nhận' WHERE id = ?", [visit.insertId]);
  const { data: ready } = await request('GET', staff + 'appointments', { cookie: doc });
  assert.equal(ready.appointments.find(item => item.id === visit.insertId).canCreateMedicalRecord, 1);
  const { data: daily } = await request('GET', examinations, { cookie: doc });
  assert.deepEqual(daily.examinations.map(item => [item.id, item.patientId, item.time]), [
    [visit.insertId, auth.data.patient.id, '23:59'],
  ]);
  assert.deepEqual((await request('GET', examinations, { cookie: outsider })).data.examinations, []);
  assert.equal((await request('POST', recordPath, { cookie: outsider, body: notes })).status, 404);
  assert.equal((await request('POST', recordPath, { cookie: admin, body: notes })).status, 403);
  assert.equal((await request('POST', recordPath, { cookie: doc, body: { diagnosis: ' ' } })).status, 400);
  await db.execute("UPDATE appointments SET exam_time = '00:00' WHERE id = ?", [visit.insertId]);
  const { data: late } = await request('GET', examinations, { cookie: doc });
  assert.deepEqual(late.examinations.map(item => [item.id, item.time, item.upcoming, item.canCreateMedicalRecord]), [
    [visit.insertId, '00:00', 0, 1],
  ]);
  const saved = await Promise.all([notes, notes].map(body => request('POST', recordPath, { cookie: doc, body })));
  assert.deepEqual(saved.map(item => item.status).sort(), [200, 201]);
  assert.deepEqual((await request('GET', examinations, { cookie: doc })).data.examinations, []);
  assert.equal((await request('POST', recordPath, { cookie: doc, body: { ...notes, diagnosis: 'Khác' } })).status, 409);
  const { data: { record } } = await request('GET', recordPath, { cookie: doc });
  assert.deepEqual({ symptoms: record.symptoms, diagnosis: record.diagnosis, carePlan: record.carePlan }, notes);
  assert.ok(record.createdAt);
  assert.equal((await request('GET', recordPath, { cookie: outsider })).status, 404);
  assert.equal((await request('GET', recordPath, { cookie: admin })).status, 403);
  assert.equal((await request('PATCH', visitPath, { cookie: doc, body: { action: 'cancel', reason } })).status, 409);
  const finished = (await request('GET', '/api/snapshot', { token })).data.appointments.find(item => item.id === visit.insertId);
  assert.equal(finished.status, 'Đã khám');
  assert.equal(finished.hasMedicalRecord, 1);
  assert.equal(finished.diagnosis, undefined);
  const visitApi = '/api/appointments/' + visit.insertId;
  assert.deepEqual((await request('GET', visitApi + '/medical-record', { token })).data.record, notes);
  assert.equal((await request('GET', visitApi + '/medical-record', { cookie: admin })).status, 401);
  for (const stars of [0, 6, 2.5, '5']) {
    assert.equal((await request('PUT', visitApi + '/rating', { token, body: { stars } })).status, 400);
  }
  const firstRating = await request('PUT', visitApi + '/rating', { token, body: { stars: 5 } });
  assert.equal(firstRating.status, 200);
  assert.equal(firstRating.data.appointments.find(item => item.id === visit.insertId).ratingStars, 5);
  assert.equal(firstRating.data.doctors.find(item => item.id === doctorId).rating, 5);

  const secondPatient = { ...patient, email: 'second-rating@example.test' };
  assert.equal((await request('POST', '/api/register', { body: secondPatient })).status, 201);
  const { data: secondLogin } = await request('POST', '/api/login', { body: secondPatient });
  const secondToken = secondLogin.token;
  assert.equal((await request('GET', visitApi + '/medical-record', { token: secondToken })).status, 404);
  assert.equal((await request('PUT', visitApi + '/rating', { token: secondToken, body: { stars: 1 } })).status, 404);
  const [secondVisit] = await db.execute(
    "INSERT INTO appointments (patient_id, doctor_id, exam_date, exam_time, reason, status) " +
    "VALUES (?, ?, ?, '10:00', 'Khám thử', 'Đã xác nhận')",
    [secondLogin.patient.id, doctorId, date],
  );
  await db.execute('UPDATE appointments SET exam_date = DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR) - INTERVAL 1 DAY WHERE id = ?', [visit.insertId]);
  const [missed] = await db.execute(
    "INSERT INTO appointments (patient_id, doctor_id, exam_date, exam_time, reason, status) " +
    "VALUES (?, ?, DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR), '00:00', 'Khám thử', 'Đã xác nhận')",
    [secondLogin.patient.id, doctorId],
  );
  const { data: ordered } = await request('GET', examinations, { cookie: doc });
  assert.deepEqual(ordered.examinations.map(item => item.id), [missed.insertId, secondVisit.insertId]);
  const missedPath = staff + 'appointments/' + missed.insertId;
  assert.equal((await request('PATCH', missedPath, { cookie: outsider, body: noShow })).status, 404);
  assert.equal((await request('PATCH', missedPath, { cookie: doc, body: noShow })).status, 200);
  assert.equal((await request('PATCH', missedPath, { cookie: doc, body: noShow })).status, 200);
  const { data: patientAfterNoShow } = await request('GET', '/api/snapshot', { token: secondToken });
  const cancelledVisit = patientAfterNoShow.appointments.find(item => item.id === missed.insertId);
  assert.deepEqual([cancelledVisit.status, cancelledVisit.cancellationReason], ['Đã hủy', 'Bệnh nhân không đến khám.']);
  assert.equal((await request('POST', missedPath + '/medical-record', { cookie: doc, body: notes })).status, 409);
  const { data: afterNoShow } = await request('GET', examinations, { cookie: doc });
  assert.deepEqual(afterNoShow.examinations.map(item => item.id), [secondVisit.insertId]);
  const [[noShowAudit]] = await db.execute(
    "SELECT COUNT(*) AS count FROM staff_activity WHERE action = 'appointment_no_show' AND target_id = ?", [missed.insertId]);
  assert.equal(noShowAudit.count, 1);
  const earlyPath = staff + 'appointments/' + secondVisit.insertId + '/medical-record';
  assert.equal((await request('POST', earlyPath, { cookie: doc, body: notes })).status, 201);
  const { data: earlySnapshot } = await request('GET', '/api/snapshot', { token: secondToken });
  const early = earlySnapshot.appointments.find(item => item.id === secondVisit.insertId);
  assert.deepEqual([early.status, early.date, early.hasMedicalRecord], ['Đã khám', date, 1]);
  await db.execute('UPDATE appointments SET exam_date = DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR) - INTERVAL 1 DAY WHERE id = ?', [secondVisit.insertId]);
  const secondRating = await request('PUT', '/api/appointments/' + secondVisit.insertId + '/rating', {
    token: secondToken, body: { stars: 2 },
  });
  assert.equal(secondRating.data.appointments.find(item => item.id === secondVisit.insertId).status, 'Đã khám');
  const average = secondRating.data.doctors.find(item => item.id === doctorId);
  assert.deepEqual([average.rating, average.ratingCount], [3.5, 2]);
  const editedRating = await request('PUT', visitApi + '/rating', { token, body: { stars: 4 } });
  const afterEdit = editedRating.data.doctors.find(item => item.id === doctorId);
  assert.deepEqual([afterEdit.rating, afterEdit.ratingCount], [3, 2]);

  assert.equal((await request('DELETE', staff + 'doctors/' + doctorId, { cookie: admin })).status, 200);
  assert.equal((await request('GET', staff + 'session', { cookie: doc })).status, 401);
  assert.equal((await request('DELETE', staff + 'doctors/' + other.data.id, { cookie: admin })).status, 200);
  assert.equal((await request('DELETE', nursePath, { cookie: admin })).status, 200);
  assert.equal((await request('DELETE', staff + 'doctors/' + nursingStaff.data.id, { cookie: admin })).status, 200);
  assert.equal((await request('DELETE', staff + 'departments/' + departmentId, { cookie: admin })).status, 200);
  const final = (await request('GET', '/api/snapshot', { token })).data;
  assert.ok(!final.specialties.includes('Khoa Nội'));
  assert.ok(!final.doctors.some(item => item.id === doctorId));
  assert.equal(final.appointments.length, 3);
  assert.equal((await request('DELETE', '/api/profile', { token, body: { password: 'wrong-password' } })).status, 403);
  assert.equal((await request('DELETE', '/api/profile', { token, body: { password } })).status, 200);
  const [[archivedVisit]] = await db.execute(
    'SELECT a.status, a.patient_id, mr.appointment_id FROM appointments a ' +
    'LEFT JOIN medical_records mr ON a.id = mr.appointment_id WHERE a.id = ?', [visit.insertId],
  );
  assert.deepEqual(archivedVisit, { status: 'Đã khám', patient_id: null, appointment_id: null });
  const [remainingRatings] = await db.execute('SELECT appointment_id, stars FROM appointment_ratings');
  assert.deepEqual(remainingRatings, [{ appointment_id: secondVisit.insertId, stars: 2 }]);
  assert.equal((await request('GET', '/api/snapshot', { token })).status, 401);
  assert.equal((await request('POST', '/api/login', { body: patient })).status, 401);
  assert.equal((await request('POST', '/api/register', { body: patient })).status, 201);
});
