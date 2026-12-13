import 'package:flutter/material.dart';

import '../../models/appointment.dart';
import '../../models/medical_record.dart';
import '../../services/clinic_service.dart';
import '../booking/booking_doctors_screen.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({
    super.key,
    required VoidCallback onBookingCompleted,
    required this.onRefresh,
  }) : _showHistory = false,
       onBookingCompleted = onBookingCompleted;

  const AppointmentsScreen.history({super.key, required this.onRefresh})
    : _showHistory = true,
      onBookingCompleted = null;

  final bool _showHistory;
  final VoidCallback? onBookingCompleted;
  final Future<void> Function() onRefresh;

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final Color primaryColor = const Color(0xFF2196F3);

  Future<void> _rate(Appointment appointment) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RatingDialog(appointment: appointment),
    );
    if (saved != true || !mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã lưu đánh giá của bạn.')));
  }

  @override
  Widget build(BuildContext context) {
    final allAppointments = ClinicService.instance.appointments;
    final showHistory = widget._showHistory;
    final appointments = allAppointments
        .where((item) => item.isCompleted == showHistory)
        .toList();
    if (showHistory) {
      appointments.sort((a, b) => b.startsAt.compareTo(a.startsAt));
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      showHistory ? 'Lịch sử bệnh án' : 'Lịch hẹn của tôi',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: showHistory
                        ? 'Cập nhật bệnh án'
                        : 'Cập nhật lịch hẹn',
                    onPressed: widget.onRefresh,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Expanded(
                child: appointments.isEmpty
                    ? showHistory
                          ? const Center(
                              child: Text('Bạn chưa có buổi khám nào.'),
                            )
                          : Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.calendar_month_outlined,
                                    size: 80,
                                    color: Colors.grey.shade400,
                                  ),

                                  const SizedBox(height: 16),

                                  const Text(
                                    'Bạn chưa có lịch hẹn nào',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),

                                  const SizedBox(height: 8),

                                  const Text(
                                    'Hãy đặt lịch khám với bác sĩ ngay nhé!',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ],
                              ),
                            )
                    : ListView.builder(
                        itemCount: appointments.length,
                        itemBuilder: (context, index) {
                          final appointment = appointments[index];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: primaryColor.withOpacity(
                                      0.1,
                                    ),
                                    child: Icon(
                                      Icons.medical_services_outlined,
                                      color: primaryColor,
                                    ),
                                  ),
                                  title: Text(
                                    appointment.doctorName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${appointment.specialty}\n'
                                    '${appointment.appointmentDate} - '
                                    '${appointment.appointmentTime}\n'
                                    'Trạng thái: ${appointment.status}'
                                    '${appointment.cancellationReason == null ? '' : '\nLý do hủy: ${appointment.cancellationReason}'}',
                                  ),
                                  isThreeLine: true,
                                ),
                                if (appointment.isCompleted)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      0,
                                      12,
                                      8,
                                    ),
                                    child: Wrap(
                                      spacing: 8,
                                      children: [
                                        if (appointment.hasMedicalRecord)
                                          TextButton.icon(
                                            onPressed: () => showDialog<void>(
                                              context: context,
                                              builder: (_) =>
                                                  _MedicalRecordDialog(
                                                    appointment: appointment,
                                                  ),
                                            ),
                                            icon: const Icon(
                                              Icons.description_outlined,
                                            ),
                                            label: const Text('Xem bệnh án'),
                                          ),
                                        if (appointment.ratingStars
                                            case final stars?)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 10,
                                            ),
                                            child: Text('$stars/5 sao'),
                                          )
                                        else
                                          TextButton.icon(
                                            onPressed: () => _rate(appointment),
                                            icon: const Icon(
                                              Icons.star_outline,
                                            ),
                                            label: const Text('Đánh giá'),
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              if (widget.onBookingCompleted case final onBookingCompleted?) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final booked = await Navigator.of(context).push(
                        MaterialPageRoute<bool>(
                          builder: (context) => const BookingDoctorsScreen(),
                        ),
                      );
                      if (booked == true && context.mounted) {
                        onBookingCompleted();
                      }
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Đặt lịch khám mới'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RatingDialog extends StatefulWidget {
  const _RatingDialog({required this.appointment});

  final Appointment appointment;

  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  int? _stars;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final stars = _stars;
    if (stars == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ClinicService.instance.rateAppointment(
        widget.appointment.id,
        stars,
      );
      if (mounted) Navigator.pop(context, true);
    } on ClinicException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('Đánh giá buổi khám'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.appointment.doctorName),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (var stars = 1; stars <= 5; stars++)
                  IconButton(
                    tooltip: '$stars sao',
                    color: Colors.orange.shade800,
                    icon: Icon(
                      stars <= (_stars ?? 0) ? Icons.star : Icons.star_outline,
                    ),
                    onPressed: _saving
                        ? null
                        : () => setState(() => _stars = stars),
                  ),
              ],
            ),
            if (_error case final message?)
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: _saving || _stars == null ? null : _save,
            child: Text(_saving ? 'Đang lưu…' : 'Lưu đánh giá'),
          ),
        ],
      ),
    );
  }
}

class _MedicalRecordDialog extends StatefulWidget {
  const _MedicalRecordDialog({required this.appointment});

  final Appointment appointment;

  @override
  State<_MedicalRecordDialog> createState() => _MedicalRecordDialogState();
}

class _MedicalRecordDialogState extends State<_MedicalRecordDialog> {
  late Future<MedicalRecord> _record = _load();

  Future<MedicalRecord> _load() =>
      ClinicService.instance.medicalRecord(widget.appointment.id);

  @override
  Widget build(BuildContext context) {
    final appointment = widget.appointment;
    return AlertDialog(
      scrollable: true,
      title: const Text('Bệnh án'),
      content: FutureBuilder<MedicalRecord>(
        future: _record,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final record = snapshot.data;
          if (record == null) {
            final error = snapshot.error;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error is ClinicException
                      ? error.message
                      : 'Không tải được bệnh án.',
                ),
                TextButton(
                  onPressed: () => setState(() => _record = _load()),
                  child: const Text('Thử lại'),
                ),
              ],
            );
          }
          final fields = {
            'Triệu chứng và ghi nhận': record.symptoms,
            'Chẩn đoán': record.diagnosis,
            'Điều trị và dặn dò': record.carePlan,
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                appointment.doctorName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '${appointment.appointmentDate} · ${appointment.appointmentTime}',
              ),
              for (final field in fields.entries) ...[
                const SizedBox(height: 14),
                Text(
                  field.key,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                SelectableText(field.value.isEmpty ? '—' : field.value),
              ],
            ],
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
