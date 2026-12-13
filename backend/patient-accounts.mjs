import { inTransaction } from './database.mjs';
import { ApiError, field } from './http.mjs';

export const phonePattern = /^0\d{9}$/;
export const patientProfileColumns = 'id, full_name AS fullName, email, phone, gender, ' +
  "COALESCE(DATE_FORMAT(date_of_birth, '%Y-%m-%d'), '') AS dateOfBirth, address";

export function patientContact(body) {
  const fullName = field(body, 'fullName', 100);
  const phone = field(body, 'phone', 10);
  if (!phonePattern.test(phone)) throw new ApiError(400, 'Số điện thoại không hợp lệ');
  return { fullName, phone };
}

export async function deletePatientAccount(db, id, { passwordHash, actor } = {}) {
  await inTransaction(db, async connection => {
    const [[patient]] = await connection.execute('SELECT password_hash FROM patients WHERE id = ? FOR UPDATE', [id]);
    if (!patient) throw new ApiError(404, 'Không tìm thấy tài khoản bệnh nhân');
    if (passwordHash !== undefined && patient.password_hash !== passwordHash) {
      throw new ApiError(403, 'Mật khẩu hiện tại không chính xác');
    }

    await connection.execute(
      'DELETE mr FROM medical_records mr JOIN appointments a ON a.id = mr.appointment_id WHERE a.patient_id = ?',
      [id],
    );
    await connection.execute(
      'DELETE r FROM appointment_ratings r JOIN appointments a ON a.id = r.appointment_id WHERE a.patient_id = ?',
      [id],
    );

    // The update trigger normally links its audit entry to the appointment's patient.
    await connection.query('SET @clinic_import = 1');
    try {
      await connection.execute(
        "UPDATE appointments SET patient_id = NULL, reason = '', cancellation_reason = NULL, " +
        "status = CASE WHEN slot_active = 1 AND status <> 'Đã khám' AND TIMESTAMP(exam_date, exam_time) > UTC_TIMESTAMP() + INTERVAL 7 HOUR " +
        "THEN 'Đã hủy' ELSE status END WHERE patient_id = ?",
        [id],
      );
    } finally {
      await connection.query('SET @clinic_import = NULL');
    }
    await connection.execute('DELETE FROM activity_log WHERE patient_id = ?', [id]);
    await connection.execute('DELETE FROM patients WHERE id = ?', [id]);
    if (actor !== undefined) {
      await connection.execute(
        "INSERT INTO staff_activity (staff_id, action, target_id) VALUES (?, 'patient_delete', ?)", [actor, id],
      );
    }
  });
}
