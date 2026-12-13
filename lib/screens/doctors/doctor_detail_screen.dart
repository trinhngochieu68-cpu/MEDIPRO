
import 'package:flutter/material.dart';
import '../../models/doctor.dart';


class DoctorDetailScreen extends StatelessWidget {
  final Doctor doctor;

  const DoctorDetailScreen({
    super.key,
    required this.doctor,
  });

  @override
  Widget build(BuildContext context) {
    final Color primaryColor = const Color(0xFF2196F3);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),

      appBar: AppBar(
        title: const Text(
          'Chi tiết bác sĩ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFF4F8FF),
        elevation: 0,
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            CircleAvatar(
              radius: 55,
              backgroundColor: primaryColor.withValues(alpha: 0.12),
              child: Icon(
                Icons.person,
                size: 65,
                color: primaryColor,
              ),
            ),

            const SizedBox(height: 15),

            Text(
              doctor.fullName,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              doctor.degree,
              style: const TextStyle(
                fontSize: 15,
                color: Colors.black54,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              doctor.specialty,
              style: TextStyle(
                fontSize: 16,
                color: primaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 20),

            // Thông tin bác sĩ
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thông tin bác sĩ',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 18),

                  Text('Vị trí: ${doctor.position.label}'),

                  const SizedBox(height: 15),

                  Text('Chuyên khoa: ${doctor.specialty}'),

                  const SizedBox(height: 15),

                  Text('Học vị: ${doctor.degree}'),

                  const SizedBox(height: 15),

                  Text('Kinh nghiệm: ${doctor.experience}'),

                  const SizedBox(height: 15),

                  Text('Nơi công tác: ${doctor.hospital}'),

                  const SizedBox(height: 15),

                  Row(
                    children: [
                      const Icon(
                        Icons.star,
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 5),
                      Expanded(child: Text(doctor.ratingLabel)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),


          ],
        ),
      ),
    );
  }
}
