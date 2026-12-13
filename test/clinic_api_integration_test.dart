import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:project_clinic/services/clinic_service.dart';

void main() {
  final localTestConfig = File('backend/data/mysql-admin.env');
  final hasTestUrl = Platform.environment.containsKey('MYSQL_TEST_URL');
  final canRun = hasTestUrl || localTestConfig.existsSync();
  test(
    'Flutter client registers, updates a profile and books through Node',
    () async {
      final server = await Process.start('node', [
        if (!hasTestUrl) '--env-file=${localTestConfig.path}',
        'backend/test-database.mjs',
      ]);
      addTearDown(() async {
        await server.stdin.close();
        final code = await server.exitCode.timeout(const Duration(seconds: 10));
        expect(code, 0);
      });
      final banner = await server.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 10));
      final baseUri = Uri.parse(banner.replaceFirst('Clinic API: ', ''));
      final clinic = ClinicService(baseUri: baseUri);

      await clinic.register(
        fullName: 'Bệnh nhân thử',
        email: 'flutter@example.test',
        phone: '0912345678',
        password: 'TestPass-1',
      );
      await clinic.login('flutter@example.test', 'TestPass-1');
      expect(clinic.specialties, contains('Tim mạch'));
      final doctor = clinic.doctors.first;
      final tomorrow = DateTime.now().toUtc().add(const Duration(hours: 31));
      final date = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
      final times = await clinic.availableTimes(doctor.id, date);
      expect(times, contains('08:00'));

      await clinic.bookAppointment(
        doctorId: doctor.id,
        date: date,
        time: '08:00',
        reason: 'Tái khám',
      );
      await clinic.updateProfile(
        fullName: 'Tên đã cập nhật',
        phone: '0912345678',
        gender: '',
        dateOfBirth: '1990-01-01',
        address: 'Hà Nội',
      );
      expect(clinic.appointments.single.doctorName, doctor.fullName);
      expect(clinic.currentPatient?.fullName, 'Tên đã cập nhật');
      await clinic.logout();
      expect(clinic.currentPatient, isNull);
      expect(clinic.appointments, isEmpty);

      await clinic.login('flutter@example.test', 'TestPass-1');
      expect(clinic.appointments.single.reason, 'Tái khám');
      expect(clinic.currentPatient?.address, 'Hà Nội');
      await expectLater(
        clinic.deleteAccount('wrong-password'),
        throwsA(
          isA<ClinicException>().having((error) => error.status, 'status', 403),
        ),
      );
      expect(clinic.currentPatient, isNotNull);
      await clinic.deleteAccount('TestPass-1');
      expect(clinic.currentPatient, isNull);
      expect(clinic.appointments, isEmpty);
      await expectLater(
        clinic.login('flutter@example.test', 'TestPass-1'),
        throwsA(
          isA<ClinicException>().having((error) => error.status, 'status', 401),
        ),
      );
    },
    skip: canRun ? false : 'Cần MYSQL_TEST_URL để chạy kiểm thử MySQL',
  );
}
