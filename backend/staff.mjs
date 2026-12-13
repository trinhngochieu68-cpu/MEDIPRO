import { randomBytes } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { cancelExpiredAppointments, clinicTodaySql } from './appointment-expiration.mjs';
import { inTransaction } from './database.mjs';
import { ApiError, emailPattern, field, hashPassword, hashToken, matchesPassword, password, readBody, send } from './http.mjs';
import { deletePatientAccount, patientProfileColumns } from './patient-accounts.mjs';

const pending = 'Chờ xác nhận';
const confirmed = 'Đã xác nhận';
const cancelled = 'Đã hủy';
const completed = 'Đã khám';
const staffPositions = new Set(['doctor', 'nurse', 'nursing_staff']);
const future = 'TIMESTAMP(exam_date, exam_time) > UTC_TIMESTAMP() + INTERVAL 7 HOUR';
const examDayOpen = 'a.exam_date >= ' + clinicTodaySql;
const noShowReason = 'Bệnh nhân không đến khám.';
const sessionSeconds = 8 * 60 * 60;
const assets = new Map([
  ['/staff', ['index.html', 'text/html']],
  ['/staff/', ['index.html', 'text/html']],
  ['/staff/app.js', ['app.js', 'text/javascript']],
  ['/staff/style.css', ['style.css', 'text/css']],
]);

async function rows(db, sql, parameters = []) {
  const [result] = await db.execute(sql, parameters);
  return result;
}

async function first(db, sql, parameters) {
  const [row] = await rows(db, sql, parameters);
  return row;
}

function audit(db, staffId, action, id) {
  return rows(db, 'INSERT INTO staff_activity (staff_id, action, target_id) VALUES (?, ?, ?)', [staffId, action, id]);
}

function publicAccount({ id, role, email, doctorId, fullName }) {
  return { id, role, email, doctorId, fullName };
}

function cookie(response, token, maxAge) {
  const secure = process.env.CLINIC_SECURE_COOKIES === '1' ? '; Secure' : '';
  response.setHeader('Set-Cookie', 'clinic_staff=' + token +
    '; HttpOnly; SameSite=Strict; Path=/api/staff; Max-Age=' + maxAge + secure);
}

function requireJsonRequest(request, needsBody) {
  const origin = request.headers.origin;
  if (origin && origin !== 'http://' + request.headers.host && origin !== 'https://' + request.headers.host) {
    throw new ApiError(403, 'Yêu cầu không đến từ cổng nhân viên');
  }
  if (request.headers['sec-fetch-site'] === 'cross-site') {
    throw new ApiError(403, 'Yêu cầu không đến từ cổng nhân viên');
  }
  if (needsBody && request.headers['content-type']?.split(';')[0].trim() !== 'application/json') {
    throw new ApiError(415, 'Yêu cầu cần dữ liệu JSON');
  }
}

function positiveId(id) {
  if (!Number.isSafeInteger(id) || id < 1 || id > 4_294_967_295) {
    throw new ApiError(400, 'Mã bản ghi không hợp lệ');
  }
  return id;
}

async function catalog(db) {
  const [departments, doctors] = await Promise.all([
    rows(db, 'SELECT id, name FROM specialties WHERE active ORDER BY name'),
    rows(db, 'SELECT d.id, d.full_name AS fullName, d.position, d.specialty_id AS departmentId, ' +
      's.name AS department, d.degree, d.experience, d.hospital, d.rating, a.email, (a.locked_at IS NOT NULL) AS accountLocked ' +
      'FROM doctors d JOIN specialties s ON s.id = d.specialty_id ' +
      'LEFT JOIN staff_accounts a ON a.doctor_id = d.id WHERE d.active ORDER BY d.full_name, d.id'),
  ]);
  return { departments, doctors };
}

async function saveDepartment(db, actor, id, body) {
  const name = field(body, 'name', 100);
  return inTransaction(db, async connection => {
    if (id) {
      const result = await rows(connection, 'UPDATE specialties SET name = ? WHERE id = ? AND active', [name, id]);
      if (!result.affectedRows) throw new ApiError(404, 'Không tìm thấy khoa/phòng');
    } else {
      const existing = await first(connection, 'SELECT id, active FROM specialties WHERE name = ? FOR UPDATE', [name]);
      if (existing?.active) throw new ApiError(409, 'Khoa/phòng này đã tồn tại');
      if (existing) {
        id = existing.id;
        await rows(connection, 'UPDATE specialties SET name = ?, active = TRUE WHERE id = ?', [name, id]);
      } else {
        const result = await rows(connection, 'INSERT INTO specialties (name) VALUES (?)', [name]);
        id = result.insertId;
      }
      await audit(connection, actor, 'department_create', id);
      return id;
    }
    await audit(connection, actor, 'department_update', id);
    return id;
  });
}

async function archiveDepartment(db, actor, id) {
  await inTransaction(db, async connection => {
    const department = await first(connection, 'SELECT id FROM specialties WHERE id = ? AND active FOR UPDATE', [id]);
    if (!department) throw new ApiError(404, 'Không tìm thấy khoa/phòng');
    if (await first(connection, 'SELECT id FROM doctors WHERE specialty_id = ? AND active LIMIT 1', [id])) {
      throw new ApiError(409, 'Hãy chuyển các bác sĩ sang khoa/phòng khác trước khi xóa.');
    }
    await rows(connection, 'UPDATE specialties SET active = FALSE WHERE id = ?', [id]);
    await audit(connection, actor, 'department_archive', id);
  });
}

async function saveDoctor(db, actor, id, input) {
  const body = { degree: '', experience: '', email: '', ...input };
  const name = field(body, 'fullName', 100);
  const position = body.position === undefined ? null : field(body, 'position', 20);
  if (position !== null && !staffPositions.has(position)) throw new ApiError(400, 'Vị trí nhân sự không hợp lệ.');
  const department = positiveId(body.departmentId);
  const degree = field(body, 'degree', 100, false);
  const experience = field(body, 'experience', 100, false);
  const hospital = field(body, 'hospital', 150);
  const email = field(body, 'email', 254, false).toLowerCase();
  const secret = body.password ? password(body) : '';
  if ((email && !emailPattern.test(email)) || (secret && secret.length < 8)) {
    throw new ApiError(400, 'Email phải hợp lệ và mật khẩu phải có ít nhất 8 ký tự.');
  }
  const hash = secret ? await hashPassword(secret) : null;

  return inTransaction(db, async connection => {
    if (!await first(connection, 'SELECT id FROM specialties WHERE id = ? AND active FOR SHARE', [department])) {
      throw new ApiError(404, 'Không tìm thấy khoa/phòng');
    }
    const editing = Boolean(id);
    if (editing) {
      const existing = await first(connection, 'SELECT id FROM doctors WHERE id = ? AND active FOR UPDATE', [id]);
      if (!existing) throw new ApiError(404, 'Không tìm thấy bác sĩ');
      await rows(connection, 'UPDATE doctors SET full_name = ?, specialty_id = ?, degree = ?, experience = ?, hospital = ?, ' +
        'position = COALESCE(?, position) WHERE id = ?', [name, department, degree, experience, hospital, position, id]);
    } else {
      const result = await rows(connection,
        'INSERT INTO doctors (full_name, specialty_id, degree, experience, hospital, position, rating) VALUES (?, ?, ?, ?, ?, ?, 0)',
        [name, department, degree, experience, hospital, position ?? 'doctor']);
      id = result.insertId;
    }
    const account = await first(connection, 'SELECT id, email FROM staff_accounts WHERE doctor_id = ?', [id]);
    if (account) {
      if (!email) throw new ApiError(400, 'Bác sĩ đang có tài khoản đăng nhập nên cần giữ email.');
      if (hash || account.email !== email) {
        await rows(connection, 'UPDATE staff_accounts SET email = ?, password_hash = COALESCE(?, password_hash) WHERE id = ?',
          [email, hash, account.id]);
        await rows(connection, 'DELETE FROM staff_sessions WHERE staff_id = ?', [account.id]);
      }
    } else if (email || hash) {
      if (!email || !hash) throw new ApiError(400, 'Nhập cả email và mật khẩu để tạo tài khoản bác sĩ.');
      await rows(connection, "INSERT INTO staff_accounts (role, doctor_id, email, password_hash) VALUES ('doctor', ?, ?, ?)",
        [id, email, hash]);
    }
    await audit(connection, actor, editing ? 'doctor_update' : 'doctor_create', id);
    return id;
  });
}

async function archiveDoctor(db, actor, id) {
  await inTransaction(db, async connection => {
    const doctor = await first(connection, 'SELECT id FROM doctors WHERE id = ? AND active FOR UPDATE', [id]);
    if (!doctor) throw new ApiError(404, 'Không tìm thấy bác sĩ');
    if (await first(connection, 'SELECT id FROM appointments WHERE doctor_id = ? AND slot_active = 1 AND status <> ? AND ' + future + ' LIMIT 1', [id, completed])) {
      throw new ApiError(409, 'Bác sĩ còn lịch khám sắp tới. Cần xử lý các lịch đó trước khi xóa.');
    }
    await rows(connection, 'UPDATE doctors SET active = FALSE WHERE id = ?', [id]);
    await rows(connection, 'DELETE ss FROM staff_sessions ss JOIN staff_accounts sa ON sa.id = ss.staff_id WHERE sa.doctor_id = ?', [id]);
    await audit(connection, actor, 'doctor_archive', id);
  });
}

async function setDoctorAccountLock(db, actor, id, { locked }) {
  if (typeof locked !== 'boolean') throw new ApiError(400, 'Trạng thái khóa tài khoản không hợp lệ');
  await inTransaction(db, async connection => {
    const doctor = await first(connection, 'SELECT id FROM doctors WHERE id = ? AND active FOR UPDATE', [id]);
    if (!doctor) throw new ApiError(404, 'Không tìm thấy bác sĩ');
    const account = await first(connection,
      "SELECT id, locked_at FROM staff_accounts WHERE doctor_id = ? AND role = 'doctor' FOR UPDATE", [id]);
    if (!account) throw new ApiError(404, 'Bác sĩ chưa có tài khoản đăng nhập');
    if (locked === Boolean(account.locked_at)) return;

    await rows(connection, 'UPDATE staff_accounts SET locked_at = IF(?, UTC_TIMESTAMP(), NULL) WHERE id = ?', [locked, account.id]);
    if (locked) await rows(connection, 'DELETE FROM staff_sessions WHERE staff_id = ?', [account.id]);
    await audit(connection, actor, locked ? 'doctor_account_lock' : 'doctor_account_unlock', id);
  });
}

async function doctorAppointments(db, doctorId, readyOnly = false) {
  await cancelExpiredAppointments(db, { doctorId });
  const canCreateRecord = 'a.patient_id IS NOT NULL AND a.status = ? AND ' + examDayOpen;
  const patientId = readyOnly ? 'a.patient_id AS patientId, ' : '';
  const where = readyOnly ? ' AND ' + canCreateRecord : '';
  const order = readyOnly ? 'a.exam_date, a.exam_time, a.id' :
    'upcoming DESC, (CASE WHEN upcoming THEN TIMESTAMP(a.exam_date, a.exam_time) END), a.exam_date DESC, a.exam_time DESC, a.id DESC';
  return rows(db, 'SELECT a.id, ' + patientId +
    "COALESCE(p.full_name, 'Tài khoản đã xóa') AS patientName, a.exam_date AS date, LEFT(a.exam_time, 5) AS time, " +
    'a.reason, a.status, a.cancellation_reason AS cancellationReason, (' + future + ' AND a.status <> ?) AS upcoming, ' +
    '(' + canCreateRecord + ') AS canCreateMedicalRecord, ' +
    'EXISTS(SELECT 1 FROM medical_records mr WHERE mr.appointment_id = a.id) AS hasMedicalRecord ' +
    'FROM appointments a LEFT JOIN patients p ON p.id = a.patient_id WHERE a.doctor_id = ?' + where + ' ORDER BY ' + order,
    readyOnly ? [completed, confirmed, doctorId, confirmed] : [completed, confirmed, doctorId]);
}

async function lockDoctorAppointment(connection, doctorId, id) {
  const owner = await first(connection, 'SELECT patient_id FROM appointments WHERE id = ? AND doctor_id = ?', [id, doctorId]);
  if (!owner?.patient_id || !await first(connection, 'SELECT id FROM patients WHERE id = ? FOR SHARE', [owner.patient_id])) {
    throw new ApiError(404, 'Không tìm thấy lịch hẹn');
  }
  const appointment = await first(connection,
    'SELECT a.status, a.cancellation_reason AS cancellationReason, (' + future + ') AS upcoming ' +
    'FROM appointments a WHERE a.id = ? AND a.doctor_id = ? FOR UPDATE',
    [id, doctorId]);
  if (!appointment) throw new ApiError(404, 'Không tìm thấy lịch hẹn');
  return appointment;
}

function medicalRecord(db, doctorId, id) {
  return first(db,
    'SELECT mr.symptoms, mr.diagnosis, mr.care_plan AS carePlan, mr.created_at AS createdAt ' +
    'FROM medical_records mr JOIN appointments a ON a.id = mr.appointment_id ' +
    'WHERE a.id = ? AND a.doctor_id = ? AND a.patient_id IS NOT NULL',
    [id, doctorId]);
}

async function saveMedicalRecord(db, account, id, input) {
  const body = { symptoms: '', carePlan: '', ...input };
  const symptoms = field(body, 'symptoms', 800, false);
  const diagnosis = field(body, 'diagnosis', 800);
  const carePlan = field(body, 'carePlan', 1000, false);
  return inTransaction(db, async connection => {
    const appointment = await lockDoctorAppointment(connection, account.doctorId, id);
    if (appointment.status === completed) {
      const saved = await first(connection,
        'SELECT symptoms, diagnosis, care_plan AS carePlan FROM medical_records WHERE appointment_id = ? FOR SHARE', [id]);
      if (saved?.symptoms === symptoms && saved.diagnosis === diagnosis && saved.carePlan === carePlan) return false;
      throw new ApiError(409, 'Lịch hẹn này đã hoàn tất.');
    }
    if (appointment.status !== confirmed) {
      throw new ApiError(409, 'Chỉ lập bệnh án cho lịch đã xác nhận và còn hạn.');
    }
    const result = await rows(connection,
      'UPDATE appointments SET status = ?, cancellation_reason = NULL WHERE id = ? AND exam_date >= ' + clinicTodaySql,
      [completed, id]);
    if (!result.affectedRows) throw new ApiError(409, 'Đã qua ngày hẹn. Lịch này đã hết hạn.');
    await rows(connection, 'INSERT INTO medical_records (appointment_id, symptoms, diagnosis, care_plan) VALUES (?, ?, ?, ?)',
      [id, symptoms, diagnosis, carePlan]);
    await audit(connection, account.id, 'medical_record_create', id);
    return true;
  });
}

async function changeAppointment(db, account, id, body) {
  const action = field(body, 'action', 20);
  if (!['confirm', 'cancel', 'no_show'].includes(action)) throw new ApiError(400, 'Thao tác lịch hẹn không hợp lệ');
  const noShow = action === 'no_show';
  let reason = noShow ? noShowReason : null;
  const allowed = noShow ? [confirmed] : [pending];
  if (action === 'cancel') {
    if (typeof body.reason !== 'string' || !body.reason.trim()) {
      throw new ApiError(400, 'Cần nhập lý do hủy lịch.');
    }
    reason = field(body, 'reason', 500);
    allowed.push(confirmed);
  }
  const status = action === 'confirm' ? confirmed : cancelled;
  await inTransaction(db, async connection => {
    const appointment = await lockDoctorAppointment(connection, account.doctorId, id);
    if (appointment.status === status && appointment.cancellationReason === reason) return;
    if ((!noShow && !appointment.upcoming) || !allowed.includes(appointment.status)) {
      throw new ApiError(409, 'Lịch hẹn đã qua hoặc trạng thái đã thay đổi.');
    }
    const dateCheck = noShow ? ' AND exam_date = ' + clinicTodaySql + ' AND NOT (' + future + ')' : '';
    const result = await rows(connection, 'UPDATE appointments SET status = ?, cancellation_reason = ? WHERE id = ?' + dateCheck,
      [status, reason, id]);
    if (!result.affectedRows) throw new ApiError(409, 'Có thể đánh dấu không đến khám từ giờ hẹn đến hết ngày hẹn.');
    await audit(connection, account.id, 'appointment_' + action, id);
  });
}

export function createStaffRoutes(db) {
  const accountQuery = 'SELECT a.id, a.role, a.email, a.doctor_id AS doctorId, d.full_name AS fullName ';
  const accounts = ' FROM staff_accounts a LEFT JOIN doctors d ON a.doctor_id = d.id ';
  const active = "a.locked_at IS NULL AND (a.role = 'admin' OR d.active = TRUE)";
  const loginAttempts = new Map();

  async function login(request, response) {
    const body = await readBody(request);
    const email = field(body, 'email', 254).toLowerCase();
    const secret = password(body);
    const address = request.socket.remoteAddress;
    const now = Date.now();
    if (loginAttempts.size >= 1000) {
      for (const [ip, attempt] of loginAttempts) {
        if (attempt.until <= now) loginAttempts.delete(ip);
      }
    }
    let attempt = loginAttempts.get(address);
    if (!attempt || attempt.until <= now) {
      if (loginAttempts.size >= 1000) throw new ApiError(429, 'Hãy thử đăng nhập lại sau ít phút.');
      attempt = { count: 0, until: now + 5 * 60 * 1000 };
      loginAttempts.set(address, attempt);
    }
    if (attempt.count++ >= 15) throw new ApiError(429, 'Hãy thử đăng nhập lại sau ít phút.');
    const account = await first(db, accountQuery + ', a.password_hash ' + accounts + 'WHERE a.email = ? AND ' + active, [email]);
    if (!await matchesPassword(secret, account?.password_hash)) {
      throw new ApiError(401, 'Email hoặc mật khẩu không chính xác');
    }
    const token = randomBytes(32).toString('hex');
    await rows(db, 'DELETE FROM staff_sessions WHERE expires_at <= ?', [now]);
    const session = await rows(db, 'INSERT INTO staff_sessions (token_hash, staff_id, expires_at) ' +
      'SELECT ?, a.id, ?' + accounts + 'WHERE a.id = ? AND a.email = ? AND a.password_hash = ? AND ' + active,
      [hashToken(token), now + sessionSeconds * 1000, account.id, email, account.password_hash]);
    if (!session.affectedRows) throw new ApiError(401, 'Email hoặc mật khẩu không chính xác');
    loginAttempts.delete(address);
    cookie(response, token, sessionSeconds);
    send(response, 200, { account: publicAccount(account) });
  }

  async function authenticate(request) {
    const token = /(?:^|;\s*)clinic_staff=([a-f0-9]{64})(?:;|$)/.exec(request.headers.cookie ?? '')?.[1];
    const tokenHash = token && hashToken(token);
    const account = tokenHash && await first(db, accountQuery + accounts +
      'JOIN staff_sessions ss ON ss.staff_id = a.id WHERE ss.token_hash = ? AND ss.expires_at > ? AND ' + active,
      [tokenHash, Date.now()]);
    if (!account) throw new ApiError(401, 'Vui lòng đăng nhập cổng nhân viên.');
    return { ...account, tokenHash };
  }

  return async function staffRoute(request, response, url) {
    const { pathname } = url;
    const method = request.method;
    const asset = assets.get(pathname);
    if (asset && method === 'GET') {
      const [file, mime] = asset;
      const bytes = await readFile(new URL('./web/' + file, import.meta.url));
      response.writeHead(200, {
        'Content-Type': mime + '; charset=utf-8',
        'Content-Security-Policy': "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; img-src 'self'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'",
        'X-Content-Type-Options': 'nosniff',
        'Cache-Control': 'no-store',
      });
      response.end(bytes);
      return true;
    }
    const base = '/api/staff/';
    if (!pathname.startsWith(base)) return false;
    if (method !== 'GET') requireJsonRequest(request, ['POST', 'PATCH'].includes(method));
    const route = pathname.slice(base.length);
    if (route === 'login' && method === 'POST') {
      await login(request, response);
      return true;
    }

    const account = await authenticate(request);
    if (route === 'session' && method === 'GET') {
      send(response, 200, { account: publicAccount(account) });
    } else if (route === 'logout' && method === 'POST') {
      await rows(db, 'DELETE FROM staff_sessions WHERE token_hash = ?', [account.tokenHash]);
      cookie(response, '', 0);
      send(response, 200, {});
    } else if (route === 'catalog' && method === 'GET') {
      if (account.role !== 'admin') throw new ApiError(403, 'Thao tác dành cho quản trị viên.');
      send(response, 200, await catalog(db));
    } else if ((route === 'appointments' || route === 'examinations') && method === 'GET') {
      if (account.role !== 'doctor') throw new ApiError(403, 'Thao tác dành cho bác sĩ.');
      send(response, 200, { [route]: await doctorAppointments(db, account.doctorId, route === 'examinations') });
    } else {
      const recordRoute = /^appointments\/(\d+)\/medical-record$/.exec(route);
      if (recordRoute && (method === 'GET' || method === 'POST')) {
        if (account.role !== 'doctor') throw new ApiError(403, 'Thao tác dành cho bác sĩ.');
        const id = positiveId(Number(recordRoute[1]));
        if (method === 'POST') {
          const created = await saveMedicalRecord(db, account, id, await readBody(request));
          send(response, created ? 201 : 200, {});
        } else {
          const record = await medicalRecord(db, account.doctorId, id);
          if (!record) throw new ApiError(404, 'Không tìm thấy bệnh án');
          send(response, 200, { record });
        }
        return true;
      }
      const patientsRoute = /^patients(?:\/(\d+))?$/.exec(route);
      if (patientsRoute) {
        if (account.role !== 'admin') throw new ApiError(403, 'Thao tác dành cho quản trị viên.');
        const patientId = patientsRoute[1] ? positiveId(Number(patientsRoute[1])) : null;
        if (!patientId && method === 'GET') {
          const patients = await rows(db, 'SELECT id, full_name AS fullName, email, phone FROM patients ORDER BY full_name, id');
          send(response, 200, { patients });
        } else if (patientId && method === 'GET') {
          const patient = await first(db, 'SELECT ' + patientProfileColumns + ' FROM patients WHERE id = ?', [patientId]);
          if (!patient) throw new ApiError(404, 'Không tìm thấy tài khoản bệnh nhân');
          send(response, 200, { patient });
        } else if (patientId && method === 'PATCH') {
          throw new ApiError(403, 'Chỉ bệnh nhân có thể sửa thông tin cá nhân của mình.');
        } else if (patientId && method === 'DELETE') {
          await deletePatientAccount(db, patientId, { actor: account.id });
          send(response, 200, {});
        } else {
          throw new ApiError(404, 'Không tìm thấy tài nguyên');
        }
        return true;
      }
      const doctorAccess = /^doctors\/(\d+)\/access$/.exec(route);
      if (doctorAccess && method === 'PATCH') {
        if (account.role !== 'admin') throw new ApiError(403, 'Thao tác dành cho quản trị viên.');
        await setDoctorAccountLock(db, account.id, positiveId(Number(doctorAccess[1])), await readBody(request));
        send(response, 200, {});
        return true;
      }
      const match = /^(doctors|departments|appointments)(?:\/(\d+))?$/.exec(route);
      if (!match) throw new ApiError(404, 'Không tìm thấy tài nguyên');
      const [, resource, rawId] = match;
      const id = rawId ? positiveId(Number(rawId)) : null;
      if (resource === 'appointments') {
        if (account.role !== 'doctor') throw new ApiError(403, 'Thao tác dành cho bác sĩ.');
        if (!id || method !== 'PATCH') throw new ApiError(404, 'Không tìm thấy tài nguyên');
        await changeAppointment(db, account, id, await readBody(request));
        send(response, 200, {});
        return true;
      }

      if (account.role !== 'admin') throw new ApiError(403, 'Thao tác dành cho quản trị viên.');
      const doctor = resource === 'doctors';
      if (id && method === 'DELETE') {
        const archive = doctor ? archiveDoctor : archiveDepartment;
        await archive(db, account.id, id);
        send(response, 200, {});
      } else if ((!id && method === 'POST') || (id && method === 'PATCH')) {
        const save = doctor ? saveDoctor : saveDepartment;
        try {
          const savedId = await save(db, account.id, id, await readBody(request));
          send(response, id ? 200 : 201, { id: savedId });
        } catch (error) {
          if (error.code === 'ER_DUP_ENTRY') {
            throw new ApiError(409, doctor ? 'Email đã được sử dụng.' : 'Tên khoa/phòng đã tồn tại.');
          }
          throw error;
        }
      } else {
        throw new ApiError(404, 'Không tìm thấy tài nguyên');
      }
    }
    return true;
  };
}
