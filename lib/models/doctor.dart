enum DoctorPosition {
  doctor('Bác sĩ'),
  nurse('Y tá'),
  nursingStaff('Điều dưỡng');

  const DoctorPosition(this.label);

  final String label;
}

class Doctor {
  final int id;
  final String fullName;
  final DoctorPosition position;
  final String specialty;
  final String degree;
  final String experience;
  final String hospital;
  final double rating;
  final int ratingCount;
  final String image;

  Doctor({
    required this.id,
    required this.fullName,
    this.position = DoctorPosition.doctor,
    required this.specialty,
    required this.degree,
    required this.experience,
    required this.hospital,
    required this.rating,
    this.ratingCount = 0,
    required this.image,
  });

  factory Doctor.fromJson(Map<String, dynamic> data) => Doctor(
    id: data['id'] as int,
    fullName: data['fullName'] as String,
    position: switch (data['position']) {
      'nurse' => DoctorPosition.nurse,
      'nursing_staff' => DoctorPosition.nursingStaff,
      _ => DoctorPosition.doctor,
    },
    specialty: data['specialty'] as String,
    degree: data['degree'] as String,
    experience: data['experience'] as String,
    hospital: data['hospital'] as String,
    rating: (data['rating'] as num).toDouble(),
    ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
    image: data['image'] as String,
  );

  String get ratingLabel =>
      ratingCount == 0 ? 'Chưa có đánh giá' : '${rating.toStringAsFixed(1)}/5';
}
