class Patient {
  final int id;
  String fullName;
  String email;
  String phone;
  String password;
  String gender;
  String dateOfBirth;
  String address;

  Patient({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.password,
    this.gender = '',
    this.dateOfBirth = '',
    this.address = '',
  });

  factory Patient.fromJson(Map<String, dynamic> data) => Patient(
    id: data['id'] as int,
    fullName: data['fullName'] as String,
    email: data['email'] as String,
    phone: data['phone'] as String,
    password: '',
    gender: data['gender'] as String,
    dateOfBirth: data['dateOfBirth'] as String,
    address: data['address'] as String,
  );
}
