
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
}
