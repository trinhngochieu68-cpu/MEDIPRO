import 'package:project_clinic/data/mock_doctors.dart';
import 'package:project_clinic/models/appointment.dart';
import 'package:project_clinic/models/doctor.dart';
import 'package:project_clinic/models/patient.dart';
import 'package:project_clinic/services/clinic_service.dart';

class FakeClinicService extends ClinicService {
  @override
  final Patient currentPatient = Patient(
    id: 1,
    fullName: 'Bệnh nhân',
    email: '',
    phone: '',
    password: '',
  );

  @override
  List<Appointment> appointments = [];

  @override
  List<Doctor> get doctors => mockDoctors;

  @override
  List<String> get specialties =>
      doctors.map((doctor) => doctor.specialty).toSet().toList();

  int refreshCount = 0;

  @override
  Future<void> refresh() async {
    refreshCount++;
  }

  @override
  Future<Set<String>> availableTimes(int doctorId, DateTime date) async => {
    '08:00',
    '09:00',
  };

  @override
  Future<void> bookAppointment({
    required int doctorId,
    required DateTime date,
    required String time,
    required String reason,
  }) async {
    final doctor = doctors.firstWhere((doctor) => doctor.id == doctorId);
    appointments.add(
      Appointment(
        id: appointments.length + 1,
        patientId: currentPatient.id,
        doctorId: doctorId,
        doctorName: doctor.fullName,
        specialty: doctor.specialty,
        appointmentDate: '${date.day}/${date.month}/${date.year}',
        appointmentTime: time,
        reason: reason,
      ),
    );
  }
}
