
import 'package:flutter/material.dart';
import '../../models/doctor.dart';
import '../../models/appointment.dart';
import '../../data/mock_appointments.dart';
import '../../services/mock_auth_service.dart';

class BookingScreen extends StatefulWidget {
  final Doctor doctor;

  const BookingScreen({
    super.key,
    required this.doctor,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final Color primaryColor = const Color(0xFF2196F3);

  DateTime? selectedDate;
  String? selectedTime;

  final TextEditingController reasonController =
  TextEditingController();

  final List<String> timeSlots = [
    '08:00',
    '09:00',
    '10:00',
    '13:00',
    '14:00',
    '15:00',
  ];
  bool isTimeBooked(String time) {
    if (selectedDate == null) {
      return false;
    }

    final date = formatDate(selectedDate!);

    return mockAppointments.any((appointment) {
      return appointment.doctorId == widget.doctor.id &&
          appointment.appointmentDate == date &&
          appointment.appointmentTime == time;
    });
  }
  Future<void> chooseDate() async {
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(
        const Duration(days: 365),
      ),
    );

    if (date != null) {
      setState(() {
        selectedDate = date;
        selectedTime = null;
      });
    }
  }

  String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  @override
  void dispose() {
    reasonController.dispose();
    super.dispose();
  }

  void confirmBooking() {
    if (selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn ngày khám'),
        ),
      );
      return;
    }

    if (selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn giờ khám'),
        ),
      );
      return;
    }

    if (reasonController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập lý do khám'),
        ),
      );
      return;
    }

    final patient = MockAuthService.currentPatient;

    if (patient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không tìm thấy thông tin bệnh nhân'),
        ),
      );
      return;
    }

    final newAppointment = Appointment(
      id: mockAppointments.isEmpty
          ? 1
          : mockAppointments
          .map((a) => a.id)
          .reduce((a, b) => a > b ? a : b) +
          1,
      patientId: patient.id,
      doctorId: widget.doctor.id,
      doctorName: widget.doctor.fullName,
      specialty: widget.doctor.specialty,
      appointmentDate: formatDate(selectedDate!),
      appointmentTime: selectedTime!,
      reason: reasonController.text.trim(),
    );

    setState(() {
      mockAppointments.add(newAppointment);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đặt lịch khám thành công!'),
        backgroundColor: Colors.green,
      ),
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),

      appBar: AppBar(
        title: const Text(
          'Đặt lịch khám',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFF4F8FF),
        elevation: 0,
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thông tin bác sĩ
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor:
                    primaryColor.withValues(alpha: 0.12),
                    child: Icon(
                      Icons.person,
                      size: 35,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.doctor.fullName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(widget.doctor.specialty),
                        const SizedBox(height: 5),
                        Text(
                          widget.doctor.hospital,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            // Chọn ngày khám
            const Text(
              'Chọn ngày khám',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            InkWell(
              onTap: chooseDate,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month,
                      color: primaryColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        selectedDate == null
                            ? 'Chọn ngày khám'
                            : formatDate(selectedDate!),
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 16),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 25),

            // Chọn giờ khám
            const Text(
              'Chọn giờ khám',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),


            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: timeSlots.map((time) {
                final isBooked = isTimeBooked(time);
                final isSelected = selectedTime == time;

                return ChoiceChip(
                  label: Text(
                    isBooked ? '$time - Đã đặt' : time,
                  ),
                  selected: isSelected,

                  selectedColor: primaryColor,

                  backgroundColor: Colors.white,

                  disabledColor: Colors.red.shade100,

                  labelStyle: TextStyle(
                    color: isBooked
                        ? Colors.red.shade800
                        : isSelected
                        ? Colors.white
                        : Colors.black87,
                    fontWeight:
                    isBooked ? FontWeight.bold : FontWeight.normal,
                  ),

                  onSelected: isBooked
                      ? null
                      : (selected) {
                    setState(() {
                      selectedTime = selected ? time : null;
                    });
                  },
                );
              }).toList(),
            ),


            const SizedBox(height: 25),

            // Lý do khám
            const Text(
              'Lý do khám',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: reasonController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Nhập lý do khám của bạn...',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: confirmBooking,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Xác nhận đặt lịch',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
