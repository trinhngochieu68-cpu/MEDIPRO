import { inTransaction } from './database.mjs';

export const clinicTodaySql = 'DATE(UTC_TIMESTAMP() + INTERVAL 7 HOUR)';
const expired = 'status IN (?, ?) AND exam_date < ' + clinicTodaySql;
const unfinished = ['Chờ xác nhận', 'Đã xác nhận'];

export async function cancelExpiredAppointments(db, { patientId, doctorId } = {}) {
  const parameters = [...unfinished];
  let scope = '';
  if (patientId !== undefined) {
    scope += ' AND patient_id = ?';
    parameters.push(patientId);
  }
  if (doctorId !== undefined) {
    scope += ' AND doctor_id = ?';
    parameters.push(doctorId);
  }
  const [appointments] = await db.execute(
    'SELECT id, patient_id AS patientId FROM appointments WHERE ' + expired + ' AND patient_id IS NOT NULL' + scope,
    parameters,
  );
  for (const appointment of appointments) {
    await inTransaction(db, async connection => {
      // Use the same lock order as saving a record or deleting an account.
      const [[owner]] = await connection.execute('SELECT id FROM patients WHERE id = ? FOR SHARE', [appointment.patientId]);
      if (!owner) return;
      await connection.execute(
        'UPDATE appointments SET status = ?, cancellation_reason = ? WHERE id = ? AND patient_id = ? AND ' + expired,
        ['Đã hủy', 'Đã qua ngày hẹn mà chưa khám.', appointment.id, appointment.patientId, ...unfinished],
      );
    });
  }
}
