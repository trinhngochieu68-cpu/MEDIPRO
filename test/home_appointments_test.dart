import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_clinic/models/appointment.dart';
import 'package:project_clinic/models/medical_record.dart';
import 'package:project_clinic/screens/home/home_screen.dart';
import 'package:project_clinic/services/clinic_service.dart';

import 'fake_clinic_service.dart';

void main() {
  late FakeClinicService clinic;

  setUp(() {
    final previous = ClinicService.instance;
    addTearDown(() => ClinicService.instance = previous);
    clinic = FakeClinicService();
    ClinicService.instance = clinic;
  });

  testWidgets('Home shows upcoming appointments one page at a time', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Appointment appointment(
      int id,
      String doctorName,
      int daysFromToday,
      String time, {
      int patientId = 1,
      String status = 'Chờ xác nhận',
    }) {
      final date = DateTime.now().add(Duration(days: daysFromToday));
      return Appointment(
        id: id,
        patientId: patientId,
        doctorId: id,
        doctorName: doctorName,
        specialty: 'Tim mạch',
        appointmentDate: '${date.day}/${date.month}/${date.year}',
        appointmentTime: time,
        reason: 'Tái khám',
        status: status,
      );
    }

    clinic.appointments = [
      appointment(1, 'Bác sĩ lịch đã qua', -2, '08:00'),
      appointment(2, 'Bác sĩ bệnh nhân khác', 1, '08:00', patientId: 2),
      appointment(6, 'Bác sĩ đã khám', 1, '09:00', status: 'Đã khám'),
    ];
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    expect(find.text('Bạn chưa có lịch hẹn sắp tới'), findsOneWidget);

    await tester.tap(find.text('Tim mạch'));
    await tester.pumpAndSettle();
    clinic.appointments.addAll([
      appointment(3, 'Bác sĩ lịch cuối', 3, '08:00'),
      appointment(4, 'Bác sĩ lịch thứ hai', 2, '10:00'),
      appointment(5, 'Bác sĩ lịch gần nhất', 2, '08:00'),
    ]);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final pages = find.byType(PageView);
    expect(find.text('Bác sĩ lịch gần nhất').hitTestable(), findsOneWidget);
    expect(find.text('Bác sĩ lịch thứ hai').hitTestable(), findsNothing);

    await tester.drag(pages, const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(find.text('Bác sĩ lịch thứ hai').hitTestable(), findsOneWidget);
    expect(find.text('Bác sĩ lịch gần nhất').hitTestable(), findsNothing);

    await tester.drag(pages, const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(find.text('Bác sĩ lịch cuối').hitTestable(), findsOneWidget);

    await tester.drag(pages, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(find.text('Bác sĩ lịch thứ hai').hitTestable(), findsOneWidget);
  });

  testWidgets('Booking saves the appointment and returns to Home', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(480, 950));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.text('Xem tất cả'));
    await tester.pumpAndSettle();
    final newBooking = find.text('Đặt lịch khám mới');
    final bookDoctor = find.text('Đặt lịch').first;
    final refreshes = clinic.refreshCount;
    await tester.tap(newBooking);
    await tester.pumpAndSettle();
    expect(clinic.refreshCount, refreshes + 1);
    await tester.tap(bookDoctor);
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Chọn bác sĩ'), findsOneWidget);
    expect(clinic.appointments, isEmpty);

    await tester.tap(bookDoctor);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'Chọn ngày khám'));
    await tester.pumpAndSettle();
    final datePicker = find.byType(DatePickerDialog);
    final localizations = MaterialLocalizations.of(tester.element(datePicker));
    await tester.tap(find.byTooltip(localizations.inputDateModeButtonLabel));
    await tester.pumpAndSettle();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    await tester.enterText(
      find.descendant(of: datePicker, matching: find.byType(TextFormField)),
      localizations.formatCompactDate(tomorrow),
    );
    await tester.tap(find.text(localizations.okButtonLabel));
    await tester.pumpAndSettle();

    await tester.tap(find.text('08:00'));
    await tester.enterText(find.byType(TextField), 'Tái khám');
    final confirm = find.text('Xác nhận đặt lịch');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    final navigation = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    expect(navigation.currentIndex, 0);
    expect(find.text('Lịch hẹn của bạn'), findsOneWidget);
    expect(
      find.text(clinic.doctors.first.fullName).hitTestable(),
      findsOneWidget,
    );
    expect(find.text('Đặt lịch khám thành công!'), findsOneWidget);
    expect(clinic.appointments.single.patientId, 1);
    expect(clinic.appointments.single.appointmentTime, '08:00');
    final homeContext = tester.element(find.byType(HomeScreen));
    expect(Navigator.of(homeContext).canPop(), isFalse);
  });

  testWidgets('Patient opens a completed medical record and rates the visit', (
    tester,
  ) async {
    final historyClinic = _HistoryClinic();
    ClinicService.instance = historyClinic;
    Appointment appointment(
      int id,
      String name, {
      bool completed = false,
      int? ratingStars,
    }) => Appointment(
      id: id,
      patientId: 1,
      doctorId: id,
      doctorName: name,
      specialty: 'Tim mạch',
      appointmentDate: '12/12/2026',
      appointmentTime: '08:00',
      reason: 'Khám',
      status: completed ? 'Đã khám' : 'Chờ xác nhận',
      hasMedicalRecord: completed && ratingStars == null,
      ratingStars: ratingStars,
    );
    historyClinic.appointments = [
      appointment(1, 'Bác sĩ đã khám', completed: true),
      appointment(2, 'Bác sĩ đang chờ'),
      appointment(3, 'Bác sĩ đã đánh giá', completed: true, ratingStars: 5),
    ];
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    final bar = find.byType(BottomNavigationBar);
    expect(
      tester.widget<BottomNavigationBar>(bar).items.map((item) => item.label),
      ['Trang chủ', 'Bác sĩ', 'Bệnh án', 'Lịch hẹn', 'Cá nhân'],
    );
    await tester.tap(find.descendant(of: bar, matching: find.text('Lịch hẹn')));
    await tester.pumpAndSettle();
    expect(find.text('Bác sĩ đang chờ'), findsOneWidget);
    expect(find.text('Bác sĩ đã khám'), findsNothing);
    expect(find.text('Đặt lịch khám mới'), findsOneWidget);

    final refreshes = historyClinic.refreshCount;
    await tester.tap(find.descendant(of: bar, matching: find.text('Bệnh án')));
    await tester.pumpAndSettle();
    expect(historyClinic.refreshCount, refreshes + 1);
    expect(find.text('Lịch sử bệnh án'), findsOneWidget);
    expect(find.text('Đặt lịch khám mới'), findsNothing);
    expect(find.text('Bác sĩ đang chờ'), findsNothing);
    expect(find.text('5/5 sao'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '5/5 sao'), findsNothing);
    expect(find.textContaining('Đổi đánh giá'), findsNothing);
    await tester.tap(find.text('Xem bệnh án'));
    await tester.pumpAndSettle();
    expect(find.text('Chẩn đoán thử'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đánh giá'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('4 sao'));
    await tester.pump();
    await tester.tap(find.text('Lưu đánh giá'));
    await tester.pumpAndSettle();
    expect(historyClinic.rating, (1, 4));
    expect(find.text('Đã lưu đánh giá của bạn.'), findsOneWidget);
  });
}

class _HistoryClinic extends FakeClinicService {
  (int, int)? rating;

  @override
  Future<MedicalRecord> medicalRecord(int appointmentId) async =>
      const MedicalRecord(
        symptoms: 'Ghi nhận thử',
        diagnosis: 'Chẩn đoán thử',
        carePlan: 'Theo dõi',
      );

  @override
  Future<void> rateAppointment(int appointmentId, int stars) async {
    rating = (appointmentId, stars);
  }
}
