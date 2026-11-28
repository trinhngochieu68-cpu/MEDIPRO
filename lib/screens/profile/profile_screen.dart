
import 'package:flutter/material.dart';
import '../../services/mock_auth_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const Color primaryColor = Color(0xFF2196F3);

  @override
  Widget build(BuildContext context) {
    final patient = MockAuthService.currentPatient;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      appBar: AppBar(
        title: const Text('Thông tin cá nhân'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: patient == null
          ? const Center(
        child: Text('Vui lòng đăng nhập để xem thông tin'),
      )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Ảnh đại diện
            const CircleAvatar(
              radius: 50,
              backgroundColor: Color(0xFFE3F2FD),
              child: Icon(
                Icons.person,
                size: 60,
                color: primaryColor,
              ),
            ),

            const SizedBox(height: 15),

            // Họ tên
            Text(
              patient.fullName,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              patient.email,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 25),

            // Thông tin cá nhân
            _buildInfoCard(
              icon: Icons.phone,
              title: 'Số điện thoại',
              value: patient.phone,
            ),

            _buildInfoCard(
              icon: Icons.wc,
              title: 'Giới tính',
              value: patient.gender.isEmpty
                  ? 'Chưa cập nhật'
                  : patient.gender,
            ),

            _buildInfoCard(
              icon: Icons.cake,
              title: 'Ngày sinh',
              value: patient.dateOfBirth.isEmpty
                  ? 'Chưa cập nhật'
                  : patient.dateOfBirth,
            ),

            _buildInfoCard(
              icon: Icons.location_on,
              title: 'Địa chỉ',
              value: patient.address.isEmpty
                  ? 'Chưa cập nhật'
                  : patient.address,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: primaryColor,
            size: 25,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
