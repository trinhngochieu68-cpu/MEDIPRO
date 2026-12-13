import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/clinic_service.dart';
import '../doctors/doctors_screen.dart';
import '../appointments/appointments_screen.dart';
import '../../models/appointment.dart';
import '../profile/profile_screen.dart';

enum _PatientTab { home, doctors, medicalHistory, appointments, profile }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Color primaryColor = const Color(0xFF2196F3);

  _PatientTab _tab = _PatientTab.home;

  static const specialtyStyles = {
    'Tim mạch': (Icons.favorite, Colors.red),
    'Da liễu': (Icons.face, Colors.orange),
    'Nhi khoa': (Icons.child_care, Colors.purple),
    'Thần kinh': (Icons.psychology, Colors.green),
  };

  List<Appointment> get upcomingAppointments {
    final clinic = ClinicService.instance;
    final patientId = clinic.currentPatient?.id;
    final now = DateTime.now();
    return clinic.appointments
        .where(
          (appointment) =>
              appointment.patientId == patientId &&
              !appointment.isCompleted &&
              appointment.startsAt.isAfter(now),
        )
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  void _selectTab(_PatientTab tab) {
    setState(() => _tab = tab);
    if (tab == _PatientTab.appointments || tab == _PatientTab.medicalHistory) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh() async {
    try {
      await ClinicService.instance.refresh();
      if (mounted) setState(() {});
    } on ClinicException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void _showHomeAfterBooking() {
    setState(() {
      _tab = _PatientTab.home;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đặt lịch khám thành công!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clinic = ClinicService.instance;
    final specialties = clinic.specialties;
    final appointments = _tab == _PatientTab.home
        ? upcomingAppointments
        : <Appointment>[];

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),

      body: _tab == _PatientTab.doctors
          ? const DoctorsScreen()
          : _tab == _PatientTab.medicalHistory
          ? AppointmentsScreen.history(
              key: const ValueKey(_PatientTab.medicalHistory),
              onRefresh: _refresh,
            )
          : _tab == _PatientTab.appointments
          ? AppointmentsScreen(
              key: const ValueKey(_PatientTab.appointments),
              onBookingCompleted: _showHomeAfterBooking,
              onRefresh: _refresh,
            )
          : _tab == _PatientTab.profile
          ? const ProfileScreen()
          : SafeArea(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Phần chào người dùng
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Xin chào,',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                clinic.currentPatient?.fullName ??
                                    'Người dùng MEDIPRO',
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),

                          CircleAvatar(
                            radius: 25,
                            backgroundColor: primaryColor,
                            child: const Icon(
                              Icons.person,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 25),

                      // Thanh tìm kiếm
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Tìm kiếm bác sĩ...',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),

                      const SizedBox(height: 25),

                      // Banner
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: primaryColor,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chăm sóc sức khỏe',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Đặt lịch khám nhanh chóng và tiện lợi',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Danh mục chuyên khoa
                      const Text(
                        'Chuyên khoa',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 15),

                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: specialties.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 0.8,
                            ),
                        itemBuilder: (context, index) {
                          final specialty = specialties[index];
                          final (icon, color) =
                              specialtyStyles[specialty] ??
                              (Icons.medical_services, primaryColor);

                          return InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (context) => DoctorsScreen(
                                    initialSpecialty: specialty,
                                  ),
                                ),
                              );
                              if (mounted) {
                                setState(() {});
                              }
                            },
                            child: Column(
                              children: [
                                Container(
                                  width: 55,
                                  height: 55,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: Icon(icon, color: color, size: 28),
                                ),

                                const SizedBox(height: 8),

                                Text(
                                  specialty,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 25),

                      // Lịch hẹn
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Lịch hẹn của bạn',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),

                          TextButton(
                            onPressed: () =>
                                _selectTab(_PatientTab.appointments),
                            child: Text(
                              'Xem tất cả',
                              style: TextStyle(color: primaryColor),
                            ),
                          ),
                        ],
                      ),

                      if (appointments.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Column(
                            children: [
                              Icon(
                                Icons.calendar_month,
                                size: 40,
                                color: Colors.blue,
                              ),
                              SizedBox(height: 10),
                              Text(
                                'Bạn chưa có lịch hẹn sắp tới',
                                style: TextStyle(
                                  color: Colors.black54,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        SizedBox(
                          height: 155,
                          child: PageView.builder(
                            itemCount: appointments.length,
                            itemBuilder: (context, index) {
                              final appointment = appointments[index];

                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: primaryColor.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      appointment.doctorName,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      appointment.specialty,
                                      style: TextStyle(
                                        color: primaryColor,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_today,
                                          size: 15,
                                          color: Colors.grey,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(appointment.appointmentDate),
                                        const SizedBox(width: 12),
                                        const Icon(
                                          Icons.access_time,
                                          size: 15,
                                          color: Colors.grey,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(appointment.appointmentTime),
                                      ],
                                    ),
                                    Text(
                                      appointment.status,
                                      style: const TextStyle(
                                        color: Colors.orange,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

      // Thanh điều hướng
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab.index,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        onTap: (index) => _selectTab(_PatientTab.values[index]),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Trang chủ',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Bác sĩ'),
          BottomNavigationBarItem(
            icon: Icon(Icons.description_outlined),
            label: 'Bệnh án',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Lịch hẹn',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Cá nhân',
          ),
        ],
      ),
    );
  }
}
