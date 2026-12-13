import { randomBytes } from 'node:crypto';
import { createServer } from 'node:http';
import { cancelExpiredAppointments } from './appointment-expiration.mjs';
import { inTransaction, openClinicDatabase } from './database.mjs';
import { ApiError, emailPattern, field, hashPassword, hashToken, matchesPassword, password, readBody, send } from './http.mjs';
import { createPasswordResetRoutes, smtpPasswordReset } from './password-reset.mjs';
import { deletePatientAccount, patientContact, patientProfileColumns, phonePattern } from './patient-accounts.mjs';
import { createStaffRoutes } from './staff.mjs';

const dayMs = 24 * 60 * 60 * 1000;
const timeSlots = ['08:00', '09:00', '10:00', '13:00', '14:00', '15:00'];
const clinicDate = new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Ho_Chi_Minh' });
function validDate(date) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) return false;
  const stamp = Date.parse(date);
  return Number.isFinite(stamp) && new Date(stamp).toISOString().slice(0, 10) === date;
}

function futureSlot(date, time) {
  return Date.parse(date + 'T' + time + ':00+07:00') > Date.now();
}

function checkExamDate(date) {
  const today = clinicDate.format(new Date());
  const latest = clinicDate.format(new Date(Date.now() + 365 * dayMs));
  if (!validDate(date) || date < today || date > latest) {
    throw new ApiError(400, 'Ngày khám ngoài khoảng có thể đặt lịch');
  }
}

const staffDirectory = 'FROM doctors d JOIN specialties s ON s.id = d.specialty_id ' +
  "LEFT JOIN staff_accounts a ON a.doctor_id = d.id AND a.role = 'doctor' ";
const canBookDoctor = "d.position = 'doctor' AND a.id IS NOT NULL";
const completed = 'Đã khám';

export function createClinicServer(db, { passwordReset = smtpPasswordReset() } = {}) {
  const reset = createPasswordResetRoutes(db, passwordReset);
  async function query(sql, parameters = []) {
    const [rows] = await db.execute(sql, parameters);
    return rows;
  }

  async function first(sql, parameters) {
    const [row] = await query(sql, parameters);
    return row;
  }

  function patient(id) {
    return first('SELECT ' + patientProfileColumns + ' FROM patients WHERE id = ?', [id]);
  }

  async function appointments(patientId) {
    await cancelExpiredAppointments(db, { patientId });
    return query(
      'SELECT a.id, a.patient_id AS patientId, a.doctor_id AS doctorId, ' +
      'd.full_name AS doctorName, s.name AS specialty, a.exam_date AS date, ' +
      'LEFT(a.exam_time, 5) AS appointmentTime, a.reason, a.status, a.cancellation_reason AS cancellationReason, ' +
      '(mr.appointment_id IS NOT NULL) AS hasMedicalRecord, r.stars AS ratingStars FROM appointments a ' +
      'JOIN doctors d ON a.doctor_id = d.id JOIN specialties s ON d.specialty_id = s.id ' +
      'LEFT JOIN medical_records mr ON mr.appointment_id = a.id LEFT JOIN appointment_ratings r ON r.appointment_id = a.id ' +
      'WHERE a.patient_id = ? ORDER BY a.exam_date, a.exam_time, a.id',
      [patientId],
    );
  }

  async function snapshot(patientId) {
    const [profile, specialties, doctors, bookings] = await Promise.all([
      patient(patientId),
      query('SELECT name FROM specialties WHERE active ORDER BY id'),
      query(
        'SELECT d.id, d.full_name AS fullName, d.position, s.name AS specialty, d.degree, ' +
        'd.experience, d.hospital, d.image, COALESCE(r.averageStars, 0) AS rating, COALESCE(r.ratingCount, 0) AS ratingCount ' +
        staffDirectory + 'LEFT JOIN (' +
        'SELECT v.doctor_id, CAST(AVG(ar.stars) AS DOUBLE) AS averageStars, COUNT(*) AS ratingCount ' +
        'FROM appointment_ratings ar JOIN appointments v ON v.id = ar.appointment_id ' +
        'WHERE v.patient_id IS NOT NULL AND v.status = ? GROUP BY v.doctor_id' +
        ") r ON r.doctor_id = d.id WHERE d.active AND s.active AND (d.position <> 'doctor' OR a.id IS NOT NULL) ORDER BY d.id",
        [completed],
      ),
      appointments(patientId),
    ]);
    if (!profile) throw new ApiError(401, 'Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.');
    return {
      patient: profile,
      specialties: specialties.map(({ name }) => name),
      doctors,
      appointments: bookings,
    };
  }

  async function authenticated(request) {
    const token = /^Bearer ([a-f0-9]{64})$/.exec(request.headers.authorization ?? '')?.[1];
    const tokenHash = token && hashToken(token);
    const session = tokenHash && await first(
      'SELECT patient_id AS patientId FROM sessions WHERE token_hash = ? AND expires_at > ?',
      [tokenHash, Date.now()],
    );
    if (!session) throw new ApiError(401, 'Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.');
    return { ...session, tokenHash };
  }

  async function register(request, response) {
    const body = await readBody(request);
    const name = field(body, 'fullName', 100);
    const email = field(body, 'email', 254).toLowerCase();
    const phone = field(body, 'phone', 10);
    const secret = password(body);
    if (!emailPattern.test(email) || !phonePattern.test(phone)) {
      throw new ApiError(400, 'Email hoặc số điện thoại không hợp lệ');
    }
    if (secret.length < 8) throw new ApiError(400, 'Mật khẩu phải có ít nhất 8 ký tự');
    const hash = await hashPassword(secret);
    try {
      await query(
        'INSERT INTO patients (full_name, email, phone, password_hash) VALUES (?, ?, ?, ?)',
        [name, email, phone, hash],
      );
    } catch (error) {
      if (error.code === 'ER_DUP_ENTRY') throw new ApiError(409, 'Email đã được sử dụng');
      throw error;
    }
    send(response, 201, {});
  }

  async function login(request, response) {
    const body = await readBody(request);
    const email = field(body, 'email', 254).toLowerCase();
    const secret = password(body);
    const account = await first('SELECT id, password_hash FROM patients WHERE email = ?', [email]);
    if (!await matchesPassword(secret, account?.password_hash)) {
      throw new ApiError(401, 'Email hoặc mật khẩu không chính xác');
    }
    const token = randomBytes(32).toString('hex');
    const now = Date.now();
    const data = await snapshot(account.id);
    await query('DELETE FROM sessions WHERE expires_at <= ?', [now]);
    await inTransaction(db, async connection => {
      const [[current]] = await connection.execute('SELECT password_hash FROM patients WHERE id = ? FOR SHARE', [account.id]);
      if (current?.password_hash !== account.password_hash) {
        throw new ApiError(401, 'Email hoặc mật khẩu không chính xác');
      }
      await connection.execute('INSERT INTO sessions (token_hash, patient_id, expires_at) VALUES (?, ?, ?)',
        [hashToken(token), account.id, now + 7 * dayMs]);
    });
    send(response, 200, { token, ...data });
  }

  async function updateProfile(request, response, patientId) {
    const body = await readBody(request);
    const { fullName, phone } = patientContact(body);
    const gender = field(body, 'gender', 40, false);
    const dateOfBirth = field(body, 'dateOfBirth', 10, false);
    const address = field(body, 'address', 250, false);
    if (dateOfBirth && (!validDate(dateOfBirth) || dateOfBirth > clinicDate.format(new Date()))) {
      throw new ApiError(400, 'Ngày sinh không hợp lệ');
    }
    await query(
      'UPDATE patients SET full_name = ?, phone = ?, gender = ?, date_of_birth = ?, address = ? WHERE id = ?',
      [fullName, phone, gender, dateOfBirth || null, address, patientId],
    );
    send(response, 200, { patient: await patient(patientId) });
  }

  async function deleteProfile(request, response, patientId) {
    const secret = password(await readBody(request));
    const patient = await first('SELECT password_hash FROM patients WHERE id = ?', [patientId]);
    if (!await matchesPassword(secret, patient?.password_hash)) {
      throw new ApiError(403, 'Mật khẩu hiện tại không chính xác');
    }
    await deletePatientAccount(db, patientId, { passwordHash: patient.password_hash });
    send(response, 200, {});
  }

  async function checkDoctor(id, connection = db) {
    if (!Number.isSafeInteger(id) || id < 1) {
      throw new ApiError(404, 'Không tìm thấy bác sĩ');
    }
    const [[doctor]] = await connection.execute(
      'SELECT d.id ' + staffDirectory + 'WHERE d.active AND s.active AND ' + canBookDoctor + ' AND d.id = ?' +
      (connection === db ? '' : ' FOR SHARE'),
      [id],
    );
    if (!doctor) {
      throw new ApiError(404, 'Không tìm thấy bác sĩ');
    }
  }

  async function patientMedicalRecord(response, patientId, appointmentId) {
    const record = await first(
      'SELECT mr.symptoms, mr.diagnosis, mr.care_plan AS carePlan ' +
      'FROM medical_records mr JOIN appointments a ON a.id = mr.appointment_id ' +
      'WHERE a.id = ? AND a.patient_id = ? AND a.status = ?',
      [appointmentId, patientId, completed],
    );
    if (!record) throw new ApiError(404, 'Không tìm thấy bệnh án.');
    send(response, 200, { record });
  }

  async function rateAppointment(request, response, patientId, appointmentId) {
    const { stars } = await readBody(request);
    if (!Number.isInteger(stars) || stars < 1 || stars > 5) {
      throw new ApiError(400, 'Vui lòng chọn từ 1 đến 5 sao.');
    }
    await inTransaction(db, async connection => {
      const [[owner]] = await connection.execute('SELECT id FROM patients WHERE id = ? FOR SHARE', [patientId]);
      if (!owner) throw new ApiError(401, 'Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.');
      const [[visit]] = await connection.execute(
        'SELECT status FROM appointments WHERE id = ? AND patient_id = ? FOR UPDATE', [appointmentId, patientId],
      );
      if (!visit) throw new ApiError(404, 'Không tìm thấy lịch hẹn.');
      if (visit.status !== completed) throw new ApiError(409, 'Chỉ đánh giá được lịch đã khám.');
      await connection.execute(
        'INSERT INTO appointment_ratings (appointment_id, stars) VALUES (?, ?) ON DUPLICATE KEY UPDATE stars = ?',
        [appointmentId, stars, stars],
      );
    });
    send(response, 200, await snapshot(patientId));
  }

  async function availability(response, url, patientId) {
    const doctorId = Number(url.searchParams.get('doctorId'));
    const date = url.searchParams.get('date') ?? '';
    await checkDoctor(doctorId);
    checkExamDate(date);
    const bookedRows = await query(
      'SELECT LEFT(exam_time, 5) AS time FROM appointments WHERE exam_date = ? AND slot_active = 1 AND (doctor_id = ? OR patient_id = ?)',
      [date, doctorId, patientId],
    );
    const booked = new Set(bookedRows.map(({ time }) => time));
    send(response, 200, {
      times: timeSlots.filter(time => !booked.has(time) && futureSlot(date, time)),
    });
  }

  async function book(request, response, patientId) {
    const body = await readBody(request);
    const doctorId = body.doctorId;
    const date = field(body, 'date', 10);
    const time = field(body, 'time', 5);
    const reason = field(body, 'reason', 500);
    if (!validDate(date) || !timeSlots.includes(time)) {
      throw new ApiError(400, 'Ngày hoặc giờ khám không hợp lệ');
    }
    const findExisting = () => first(
      'SELECT reason FROM appointments WHERE patient_id = ? AND doctor_id = ? AND exam_date = ? AND exam_time = ? AND slot_active = 1',
      [patientId, doctorId, date, time],
    );
    if ((await findExisting())?.reason === reason) {
      send(response, 200, { appointments: await appointments(patientId) });
      return;
    }
    checkExamDate(date);
    if (!futureSlot(date, time)) {
      throw new ApiError(400, 'Giờ khám đã qua');
    }
    let status = 201;
    try {
      await inTransaction(db, async connection => {
        const [[owner]] = await connection.execute('SELECT id FROM patients WHERE id = ? FOR SHARE', [patientId]);
        if (!owner) throw new ApiError(401, 'Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.');
        await checkDoctor(doctorId, connection);
        await connection.execute(
          'INSERT INTO appointments (patient_id, doctor_id, exam_date, exam_time, reason) VALUES (?, ?, ?, ?, ?)',
          [patientId, doctorId, date, time, reason],
        );
      });
    } catch (error) {
      if (error.code !== 'ER_DUP_ENTRY') throw error;
      if ((await findExisting())?.reason !== reason) {
        throw new ApiError(409, 'Khung giờ này đã được đặt. Vui lòng chọn giờ khác.');
      }
      status = 200;
    }
    send(response, status, { appointments: await appointments(patientId) });
  }

  const staff = createStaffRoutes(db);
  const server = createServer({ requestTimeout: 20_000 }, async (request, response) => {
    try {
      const url = new URL(request.url, 'http://localhost');
      if (await staff(request, response, url)) return;
      const route = request.method + ' ' + url.pathname;
      switch (route) {
        case 'GET /health':
          await query('SELECT 1');
          return send(response, 200, { status: 'ok' });
        case 'POST /api/register': return await register(request, response);
        case 'POST /api/login': return await login(request, response);
        case 'POST /api/password-reset/request': return await reset(request, response);
        case 'POST /api/password-reset/confirm': return await reset(request, response, true);
      }
      const { patientId, tokenHash } = await authenticated(request);
      const appointmentDetail = /^\/api\/appointments\/(\d+)\/(medical-record|rating)$/.exec(url.pathname);
      if (appointmentDetail) {
        const appointmentId = Number(appointmentDetail[1]);
        if (!Number.isInteger(appointmentId) || appointmentId < 1 || appointmentId > 4_294_967_295) {
          throw new ApiError(404, 'Không tìm thấy lịch hẹn.');
        }
        if (request.method === 'GET' && appointmentDetail[2] === 'medical-record') {
          return await patientMedicalRecord(response, patientId, appointmentId);
        }
        if (request.method === 'PUT' && appointmentDetail[2] === 'rating') {
          return await rateAppointment(request, response, patientId, appointmentId);
        }
      }
      switch (route) {
        case 'GET /api/snapshot': return send(response, 200, await snapshot(patientId));
        case 'PATCH /api/profile': return await updateProfile(request, response, patientId);
        case 'DELETE /api/profile': return await deleteProfile(request, response, patientId);
        case 'GET /api/availability': return await availability(response, url, patientId);
        case 'POST /api/appointments': return await book(request, response, patientId);
        case 'POST /api/logout':
          await query('DELETE FROM sessions WHERE token_hash = ?', [tokenHash]);
          return send(response, 200, {});
        default: throw new ApiError(404, 'Không tìm thấy tài nguyên');
      }
    } catch (error) {
      if (error instanceof ApiError) {
        send(response, error.status, { message: error.message });
      } else {
        console.error('Clinic API request failed', error.code ?? error.name);
        send(response, 500, { message: 'Máy chủ gặp lỗi. Vui lòng thử lại.' });
      }
    }
  });
  let expirationTimer;
  async function refreshExpiredAppointments() {
    try {
      await cancelExpiredAppointments(db);
    } catch (error) {
      console.error('Appointment expiration failed', error.code ?? error.name);
    } finally {
      if (server.listening) {
        expirationTimer = setTimeout(refreshExpiredAppointments, 60_000).unref();
      }
    }
  }
  server.once('listening', refreshExpiredAppointments);
  server.once('close', () => clearTimeout(expirationTimer));
  return server;
}

if (import.meta.main) {
  const host = process.env.CLINIC_HOST ?? '127.0.0.1';
  const port = Number(process.env.CLINIC_PORT ?? 8080);
  try {
    const db = await openClinicDatabase();
    const server = createClinicServer(db);
    server.on('error', async error => {
      console.error('Không mở được cổng API MySQL:', error.code ?? error.name);
      await db.end();
      process.exitCode = 1;
    });
    server.once('close', () => void db.end());
    for (const signal of ['SIGINT', 'SIGTERM']) {
      process.once(signal, () => server.close());
    }
    server.listen(port, host, () => console.log('Clinic API: http://' + host + ':' + server.address().port));
  } catch (error) {
    console.error('Không khởi tạo được MySQL:', error.code ?? error.message);
    process.exitCode = 1;
  }
}
