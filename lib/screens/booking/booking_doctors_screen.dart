import 'package:flutter/material.dart';

import '../../services/clinic_service.dart';
import '../../models/doctor.dart';
import 'booking_screen.dart';

class BookingDoctorsScreen extends StatefulWidget {
  const BookingDoctorsScreen({super.key});

  @override
  State<BookingDoctorsScreen> createState() => _BookingDoctorsScreenState();
}

class _BookingDoctorsScreenState extends State<BookingDoctorsScreen> {
  final Color primaryColor = const Color(0xFF2196F3);
  final ClinicService clinic = ClinicService.instance;
  late Future<void> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = clinic.refresh();
  }

  Future<void> _reload() async {
    final catalog = clinic.refresh();
    setState(() => _catalog = catalog);
    try {
      await catalog;
    } on Object {
      // The FutureBuilder displays the error and retry action.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      appBar: AppBar(
        title: const Text('Chọn bác sĩ'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: FutureBuilder<void>(
        future: _catalog,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      error is ClinicException
                          ? error.message
                          : 'Không tải được danh sách bác sĩ.',
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: _reload,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: _doctorList(
              clinic.doctors
                  .where((doctor) => doctor.position == DoctorPosition.doctor)
                  .toList(),
            ),
          );
        },
      ),
    );
  }

  Widget _doctorList(List<Doctor> doctors) {
    if (doctors.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: const [
          Text('Chưa có bác sĩ để đặt lịch.', textAlign: TextAlign.center),
        ],
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: doctors.length,
      itemBuilder: (_, index) {
        final Doctor doctor = doctors[index];

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: primaryColor.withValues(alpha: 0.1),
                  child: Icon(Icons.person, size: 32, color: primaryColor),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.fullName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        doctor.degree,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        doctor.specialty,
                        style: TextStyle(color: primaryColor, fontSize: 13),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        doctor.experience,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        doctor.ratingLabel,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                ElevatedButton(
                  onPressed: () async {
                    final booked = await Navigator.of(context).push(
                      MaterialPageRoute<bool>(
                        builder: (context) => BookingScreen(doctor: doctor),
                      ),
                    );
                    if (booked == true && mounted) {
                      Navigator.pop(context, true);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  child: const Text('Đặt lịch'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
