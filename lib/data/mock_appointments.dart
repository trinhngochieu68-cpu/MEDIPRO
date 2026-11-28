
import '../models/appointment.dart';

List<Appointment> mockAppointments = [
  Appointment(
    id: 1,
    patientId: 1,
    doctorId: 1,
    doctorName: 'Nguyễn Hoàng Minh',
    specialty: 'Tim mạch',
    appointmentDate: '30/11/2026',
    appointmentTime: '08:00',
    reason: 'Khám tim mạch định kỳ',
    status: 'Đã xác nhận',
  ),

  Appointment(
    id: 2,
    patientId: 2,
    doctorId: 1,
    doctorName: 'Nguyễn Hoàng Minh',
    specialty: 'Tim mạch',
    appointmentDate: '30/11/2026',
    appointmentTime: '09:00',
    reason: 'Kiểm tra sức khỏe',
    status: 'Chờ xác nhận',
  ),

  Appointment(
    id: 3,
    patientId: 1,
    doctorId: 2,
    doctorName: 'Trần Thị Thu Hà',
    specialty: 'Da liễu',
    appointmentDate: '30/11/2026',
    appointmentTime: '10:00',
    reason: 'Khám da liễu',
    status: 'Đã xác nhận',
  ),

  Appointment(
    id: 4,
    patientId: 2,
    doctorId: 3,
    doctorName: 'Phạm Đức Anh',
    specialty: 'Nhi khoa',
    appointmentDate: '01/12/2026',
    appointmentTime: '08:00',
    reason: 'Khám tổng quát',
    status: 'Chờ xác nhận',
  ),

  Appointment(
    id: 5,
    patientId: 1,
    doctorId: 4,
    doctorName: 'Lê Minh Tuấn',
    specialty: 'Thần kinh',
    appointmentDate: '01/12/2026',
    appointmentTime: '14:00',
    reason: 'Tái khám',
    status: 'Đã xác nhận',
  ),

  Appointment(
    id: 6,
    patientId: 2,
    doctorId: 5,
    doctorName: 'Đỗ Ngọc Lan',
    specialty: 'Tim mạch',
    appointmentDate: '02/12/2026',
    appointmentTime: '15:00',
    reason: 'Kiểm tra sức khỏe',
    status: 'Chờ xác nhận',
  ),
];
