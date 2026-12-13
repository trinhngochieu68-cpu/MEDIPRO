import 'package:flutter/material.dart';

import '../../models/doctor.dart';
import '../../services/clinic_service.dart';

class BookingScreen extends StatefulWidget {
  final Doctor doctor;

  const BookingScreen({super.key, required this.doctor});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final Color primaryColor = const Color(0xFF2196F3);

  DateTime? selectedDate;
  String? selectedTime;

  final TextEditingController reasonController = TextEditingController();

  Set<String> availableTimes = {};
  bool loadingTimes = false;
  bool saving = false;

  Future<void> chooseDate() async {
    final clinicNow = DateTime.now().toUtc().add(const Duration(hours: 7));
    final today = DateTime(clinicNow.year, clinicNow.month, clinicNow.day);
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? today,
      firstDate: today,
      lastDate: DateTime(today.year, today.month, today.day + 365),
    );
    if (date != null && mounted) await _loadTimes(date);
  }

  Future<void> _loadTimes(DateTime date) async {
    setState(() {
      selectedDate = date;
      selectedTime = null;
      availableTimes = {};
      loadingTimes = true;
    });
    try {
      final times = await ClinicService.instance.availableTimes(
        widget.doctor.id,
        date,
      );
      if (!mounted || selectedDate != date) return;
      setState(() => availableTimes = times);
    } on ClinicException catch (error) {
      if (mounted && selectedDate == date) _showMessage(error.message);
    } finally {
      if (mounted && selectedDate == date) {
        setState(() => loadingTimes = false);
      }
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> confirmBooking() async {
    if (saving) return;
    final date = selectedDate;
    final time = selectedTime;
    final reason = reasonController.text.trim();
    if (date == null) {
      _showMessage('Vui lòng chọn ngày khám');
      return;
    }
    if (time == null) {
      _showMessage('Vui lòng chọn giờ khám');
      return;
    }
    if (reason.isEmpty) {
      _showMessage('Vui lòng nhập lý do khám');
      return;
    }

    setState(() => saving = true);
    try {
      await ClinicService.instance.bookAppointment(
        doctorId: widget.doctor.id,
        date: date,
        time: time,
        reason: reason,
      );
      if (mounted) Navigator.pop(context, true);
    } on ClinicException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
      if (error.status == 409) await _loadTimes(date);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: Scaffold(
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
                      backgroundColor: primaryColor.withValues(alpha: 0.12),
                      child: Icon(Icons.person, size: 35, color: primaryColor),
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
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              InkWell(
                onTap: saving ? null : chooseDate,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_month, color: primaryColor),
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
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              if (loadingTimes)
                const Center(child: CircularProgressIndicator())
              else if (selectedDate == null)
                const Text('Chọn ngày để xem giờ còn trống')
              else if (availableTimes.isEmpty)
                const Text('Không có giờ trống. Vui lòng thử chọn ngày khác.')
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: availableTimes.map((time) {
                    final isSelected = selectedTime == time;
                    return ChoiceChip(
                      label: Text(time),
                      selected: isSelected,
                      selectedColor: primaryColor,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.black87,
                      ),
                      onSelected: saving
                          ? null
                          : (selected) {
                              setState(
                                () => selectedTime = selected ? time : null,
                              );
                            },
                    );
                  }).toList(),
                ),

              const SizedBox(height: 25),

              // Lý do khám
              const Text(
                'Lý do khám',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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
                  onPressed: saving || loadingTimes ? null : confirmBooking,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    saving ? 'Đang lưu lịch...' : 'Xác nhận đặt lịch',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
