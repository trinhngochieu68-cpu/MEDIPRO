class Appointment {
  final int id;
  final int patientId;
  final int doctorId;
  final String doctorName;
  final String specialty;
  final String appointmentDate;
  final String appointmentTime;
  final String reason;
  final String? cancellationReason;
  final bool hasMedicalRecord;
  final int? ratingStars;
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
    this.cancellationReason,
    this.hasMedicalRecord = false,
    this.ratingStars,
    this.status = 'Chờ xác nhận',
  });

  factory Appointment.fromJson(Map<String, dynamic> data) {
    final date = (data['date'] as String).split('-');
    return Appointment(
      id: data['id'] as int,
      patientId: data['patientId'] as int,
      doctorId: data['doctorId'] as int,
      doctorName: data['doctorName'] as String,
      specialty: data['specialty'] as String,
      appointmentDate: '${date[2]}/${date[1]}/${date[0]}',
      appointmentTime: data['appointmentTime'] as String,
      reason: data['reason'] as String,
      cancellationReason: data['cancellationReason'] as String?,
      hasMedicalRecord:
          data['hasMedicalRecord'] == 1 || data['hasMedicalRecord'] == true,
      ratingStars: (data['ratingStars'] as num?)?.toInt(),
      status: data['status'] as String,
    );
  }

  bool get isCompleted => status == 'Đã khám';

  DateTime get startsAt {
    final date = appointmentDate.split('/');
    final year = date[2];
    final month = date[1].padLeft(2, '0');
    final day = date[0].padLeft(2, '0');
    return DateTime.parse('$year-$month-${day}T$appointmentTime:00+07:00');
  }
}
