
import '../models/patient.dart';
import '../data/mock_patients.dart';

class MockAuthService {
  // Lưu bệnh nhân đang đăng nhập
  static Patient? currentPatient;

  // Xử lý đăng nhập
  static Patient? login(String email, String password) {
    try {
      Patient patient = mockPatients.firstWhere(
            (p) => p.email == email && p.password == password,
      );

      currentPatient = patient;
      return patient;
    } catch (e) {
      return null;
    }
  }

  // Xử lý đăng ký
  static String? register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) {
    // Kiểm tra email đã tồn tại
    bool emailExists = mockPatients.any(
          (p) => p.email.toLowerCase() == email.toLowerCase(),
    );

    if (emailExists) {
      return 'Email đã được sử dụng';
    }

    // Tạo mã bệnh nhân mới
    int newId = mockPatients.isEmpty
        ? 1
        : mockPatients
        .map((p) => p.id)
        .reduce((a, b) => a > b ? a : b) +
        1;

    // Tạo bệnh nhân mới
    Patient newPatient = Patient(
      id: newId,
      fullName: fullName,
      email: email,
      phone: phone,
      password: password,
    );

    // Thêm vào danh sách
    mockPatients.add(newPatient);

    return null;
  }
  // Xử lý đăng xuất
  static void logout() {
    currentPatient = null;
  }
}
