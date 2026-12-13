import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_clinic/main.dart';
import 'package:project_clinic/screens/profile/profile_screen.dart';
import 'package:project_clinic/services/clinic_service.dart';

import 'fake_clinic_service.dart';

void main() {
  testWidgets('MEDIPRO starts on the sign-in screen', (WidgetTester tester) async {
    final previous = ClinicService.instance;
    ClinicService.instance = FakeClinicService();
    addTearDown(() => ClinicService.instance = previous);
    await tester.pumpWidget(const MyApp());

    expect(find.text('MEDIPRO'), findsOneWidget);
    expect(find.text('ĐĂNG NHẬP'), findsOneWidget);
  });

  testWidgets('Patient can reset the password from the login screen', (
    WidgetTester tester,
  ) async {
    final previous = ClinicService.instance;
    final clinic = _PasswordResetClinic();
    ClinicService.instance = clinic;
    addTearDown(() => ClinicService.instance = previous);
    await tester.pumpWidget(const MyApp());
    await tester.enterText(
      find.byType(TextField).first,
      'patient@example.test',
    );
    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
    expect(find.text('patient@example.test'), findsOneWidget);

    await tester.tap(find.text('Gửi mã xác nhận'));
    await tester.pumpAndSettle();
    expect(clinic.requestedEmail, 'patient@example.test');
    final inputs = find.byType(TextFormField);
    await tester.enterText(inputs.at(0), '012345');
    await tester.enterText(inputs.at(1), 'New-password');
    await tester.enterText(inputs.at(2), 'Mismatch');
    final submit = find.text('Đổi mật khẩu');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu nhập lại không khớp'), findsOneWidget);
    expect(clinic.resetCredentials, isNull);

    await tester.enterText(inputs.at(2), 'New-password');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(clinic.resetCredentials, (
      'patient@example.test',
      '012345',
      'New-password',
    ));
    expect(find.text('ĐĂNG NHẬP'), findsOneWidget);
  });

  testWidgets('Patient confirms account deletion from the profile', (
    tester,
  ) async {
    final previous = ClinicService.instance;
    final clinic = _DeleteAccountClinic();
    ClinicService.instance = clinic;
    addTearDown(() => ClinicService.instance = previous);
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    final action = find.text('Xóa tài khoản');
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();

    final submit = find.widgetWithText(FilledButton, 'Xóa vĩnh viễn');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    final password = find.byType(TextField);
    await tester.enterText(password, 'incorrect');
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu hiện tại không chính xác'), findsOneWidget);
    expect(clinic.deleted, isFalse);

    await tester.enterText(password, 'Patient-test-1');
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(clinic.deleted, isTrue);
    expect(find.text('ĐĂNG NHẬP'), findsOneWidget);
  });
}

class _DeleteAccountClinic extends FakeClinicService {
  bool deleted = false;

  @override
  Future<void> deleteAccount(String password) async {
    if (password != 'Patient-test-1') {
      throw const ClinicException(
        'Mật khẩu hiện tại không chính xác',
        status: 403,
      );
    }
    deleted = true;
  }
}

class _PasswordResetClinic extends ClinicService {
  String? requestedEmail;
  (String, String, String)? resetCredentials;

  @override
  Future<void> requestPasswordReset(String email) async {
    requestedEmail = email;
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    resetCredentials = (email, code, password);
  }
}
