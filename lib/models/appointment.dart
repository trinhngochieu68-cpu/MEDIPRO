
class Appointment {
  final int id;
  final int patientId;
  final int doctorId;
  final String doctorName;
  final String specialty;
  final String appointmentDate;
  final String appointmentTime;
  final String reason;
  String status;

  Appointment({
    required this.id,
    required this.patientId,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.appointmentDate,
    required this.appointmentTime,
    required this.reason,
    this.status = 'Chờ xác nhận',
  });
}
