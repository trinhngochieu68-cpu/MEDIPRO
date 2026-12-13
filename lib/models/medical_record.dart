class MedicalRecord {
  const MedicalRecord({
    required this.symptoms,
    required this.diagnosis,
    required this.carePlan,
  });

  final String symptoms;
  final String diagnosis;
  final String carePlan;

  factory MedicalRecord.fromJson(Map<String, dynamic> data) => MedicalRecord(
    symptoms: data['symptoms'] as String,
    diagnosis: data['diagnosis'] as String,
    carePlan: data['carePlan'] as String,
  );
}
