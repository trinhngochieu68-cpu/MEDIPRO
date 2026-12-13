import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_clinic/models/doctor.dart';
import 'package:project_clinic/screens/booking/booking_doctors_screen.dart';
import 'package:project_clinic/screens/doctors/doctors_screen.dart';
import 'package:project_clinic/screens/home/home_screen.dart';
import 'package:project_clinic/services/clinic_service.dart';

import 'fake_clinic_service.dart';

void main() {
  testWidgets('Tapping a specialty opens its doctors', (tester) async {
    final previous = ClinicService.instance;
    addTearDown(() => ClinicService.instance = previous);
    final clinic = FakeClinicService();
    ClinicService.instance = clinic;
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    for (final specialty in ['Tim mạch', 'Da liễu', 'Nhi khoa', 'Thần kinh']) {
      await tester.tap(find.text(specialty));
      await tester.pumpAndSettle();

      expect(find.text('Danh sách bác sĩ'), findsOneWidget);
      for (final doctor in clinic.doctors) {
        expect(
          find.text(doctor.fullName),
          doctor.specialty == specialty ? findsOneWidget : findsNothing,
        );
      }

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Chuyên khoa'), findsOneWidget);
    }

    await tester.tap(find.text('Bác sĩ'));
    await tester.pumpAndSettle();
    final allDoctors = find.widgetWithText(ChoiceChip, 'Tất cả');
    expect(tester.widget<ChoiceChip>(allDoctors).selected, isTrue);
  });

  testWidgets('Directory shows positions but booking lists only doctors', (
    tester,
  ) async {
    final previous = ClinicService.instance;
    addTearDown(() => ClinicService.instance = previous);
    final clinic = _StaffDirectoryClinic();
    ClinicService.instance = clinic;
    await tester.pumpWidget(const MaterialApp(home: DoctorsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Bác sĩ'), findsOneWidget);
    expect(find.text('Y tá'), findsOneWidget);
    expect(find.text('Điều dưỡng'), findsOneWidget);
    await tester.tap(find.text('Điều dưỡng thử'));
    await tester.pumpAndSettle();
    expect(find.text('Vị trí: Điều dưỡng'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MaterialApp(home: BookingDoctorsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Bác sĩ thử'), findsOneWidget);
    expect(find.text('Bác sĩ'), findsNothing);
    expect(find.text('Y tá thử'), findsNothing);
    expect(find.text('Điều dưỡng thử'), findsNothing);
  });
}

class _StaffDirectoryClinic extends FakeClinicService {
  @override
  final List<Doctor> doctors = [
    for (final position in DoctorPosition.values)
      Doctor(
        id: position.index + 1,
        fullName: '${position.label} thử',
        position: position,
        specialty: 'Tim mạch',
        degree: '',
        experience: '',
        hospital: 'MEDIPRO',
        rating: 0,
        image: '',
      ),
  ];
}
