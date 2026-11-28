
import 'package:flutter/material.dart';
import '../../services/mock_auth_service.dart';
import '../doctors/doctors_screen.dart';
import '../appointments/appointments_screen.dart';
import '../../data/mock_appointments.dart';
import '../../models/appointment.dart';
import '../../services/mock_auth_service.dart';
import '../profile/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Color primaryColor = const Color(0xFF2196F3);

  int selectedIndex = 0;

  final List<Map<String, dynamic>> specialties = [
    {
      'name': 'Tim mạch',
      'icon': Icons.favorite,
      'color': Colors.red,
    },
    {
      'name': 'Da liễu',
      'icon': Icons.face,
      'color': Colors.orange,
    },
    {
      'name': 'Nhi khoa',
      'icon': Icons.child_care,
      'color': Colors.purple,
    },
    {
      'name': 'Thần kinh',
      'icon': Icons.psychology,
      'color': Colors.green,
    },
  ];
  List<Appointment> get upcomingAppointments {
    final patient = MockAuthService.currentPatient;

    if (patient == null) {
      return [];
    }

    final now = DateTime.now();

    final appointments = mockAppointments.where((appointment) {
      if (appointment.patientId != patient.id) {
        return false;
      }

      final dateParts = appointment.appointmentDate.split('/');
      final timeParts = appointment.appointmentTime.split(':');

      final appointmentDateTime = DateTime(
        int.parse(dateParts[2]),
        int.parse(dateParts[1]),
        int.parse(dateParts[0]),
        int.parse(timeParts[0]),
        int.parse(timeParts[1]),
      );

      return appointmentDateTime.isAfter(now);
    }).toList();

    appointments.sort((a, b) {
      final dateA = a.appointmentDate.split('/');
      final timeA = a.appointmentTime.split(':');

      final dateB = b.appointmentDate.split('/');
      final timeB = b.appointmentTime.split(':');

      final dateTimeA = DateTime(
        int.parse(dateA[2]),
        int.parse(dateA[1]),
        int.parse(dateA[0]),
        int.parse(timeA[0]),
        int.parse(timeA[1]),
      );

      final dateTimeB = DateTime(
        int.parse(dateB[2]),
        int.parse(dateB[1]),
        int.parse(dateB[0]),
        int.parse(timeB[0]),
        int.parse(timeB[1]),
      );

      return dateTimeA.compareTo(dateTimeB);
    });

    return appointments;
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),

      body: selectedIndex == 1 ? const DoctorsScreen() : selectedIndex == 2 ? const AppointmentsScreen(): selectedIndex == 3 ? const ProfileScreen()
          : SafeArea(
        child: SingleChildScrollView(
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
                        MockAuthService.currentPatient?.fullName ?? 'Người dùng MEDIPRO',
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
                  final item = specialties[index];

                  return Column(
                    children: [
                      Container(
                        width: 55,
                        height: 55,
                        decoration: BoxDecoration(
                          color: (item['color'] as Color)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          item['icon'] as IconData,
                          color: item['color'] as Color,
                          size: 28,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        item['name'] as String,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 25),

              // Lịch hẹn
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Lịch hẹn của bạn',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  TextButton(
                    onPressed: () {
                      setState(() {
                        selectedIndex = 2;
                      });
                    },
                    child: Text(
                      'Xem tất cả',
                      style: TextStyle(color: primaryColor),
                    ),
                  ),
                ],
              ),


              if (upcomingAppointments.isEmpty)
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
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: upcomingAppointments.length,
                    itemBuilder: (context, index) {
                      final appointment = upcomingAppointments[index];

                      return Container(
                        width: 270,
                        margin: const EdgeInsets.only(right: 12),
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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

      // Thanh điều hướng
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Trang chủ',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Bác sĩ',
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
