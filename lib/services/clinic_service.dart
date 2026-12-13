import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/appointment.dart';
import '../models/doctor.dart';
import '../models/medical_record.dart';
import '../models/patient.dart';

class ClinicException implements Exception {
  const ClinicException(this.message, {this.status});

  final String message;
  final int? status;
}

class ClinicService {
  ClinicService({Uri? baseUri})
    : _baseUri =
          baseUri ??
          Uri.parse(
            const String.fromEnvironment(
              'CLINIC_API_URL',
              defaultValue: kDebugMode ? 'http://10.0.2.2:8080' : '',
            ),
          );

  static ClinicService instance = ClinicService();

  final Uri _baseUri;
  late final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);
  String? _token;
  int _revision = 0;
  Patient? _patient;
  List<Appointment> _appointments = const [];
  List<Doctor> _doctors = const [];
  List<String> _specialties = const [];

  Patient? get currentPatient => _patient;
  List<Appointment> get appointments => _appointments;
  List<Doctor> get doctors => _doctors;
  List<String> get specialties => _specialties;

  Future<void> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    await _request(
      'POST',
      '/api/register',
      body: {
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
      },
    );
  }

  Future<void> login(String email, String password) async {
    final data = await _request(
      'POST',
      '/api/login',
      body: {'email': email, 'password': password},
    );
    _applySnapshot(data);
    _token = data['token'] as String;
  }

  Future<void> requestPasswordReset(String email) async {
    await _request(
      'POST',
      '/api/password-reset/request',
      body: {'email': email},
    );
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) async {
    await _request(
      'POST',
      '/api/password-reset/confirm',
      body: {'email': email, 'code': code, 'password': password},
    );
  }

  Future<void> logout() async {
    final token = _token;
    _clearSession();
    if (token != null) {
      try {
        await _request('POST', '/api/logout', token: token);
      } on ClinicException {
        // The local session is cleared even when the server is offline.
      }
    }
  }

  Future<void> deleteAccount(String password) async {
    final token = _token;
    await _request(
      'DELETE',
      '/api/profile',
      token: token,
      body: {'password': password},
    );
    if (token == _token) _clearSession();
  }

  void _clearSession() {
    _token = null;
    _revision++;
    _patient = null;
    _appointments = const [];
    _doctors = const [];
    _specialties = const [];
  }

  Future<void> refresh() async {
    final revision = _revision;
    final data = await _request('GET', '/api/snapshot', token: _token);
    if (revision == _revision) _applySnapshot(data);
  }

  Future<Set<String>> availableTimes(int doctorId, DateTime date) async {
    final data = await _request(
      'GET',
      '/api/availability',
      token: _token,
      query: {'doctorId': '$doctorId', 'date': _isoDate(date)},
    );
    return Set<String>.from(data['times'] as List);
  }

  Future<void> bookAppointment({
    required int doctorId,
    required DateTime date,
    required String time,
    required String reason,
  }) async {
    final token = _token;
    final data = await _request(
      'POST',
      '/api/appointments',
      token: token,
      body: {
        'doctorId': doctorId,
        'date': _isoDate(date),
        'time': time,
        'reason': reason,
      },
    );
    if (token == _token) {
      _appointments = _readAppointments(data);
      _revision++;
    }
  }

  Future<MedicalRecord> medicalRecord(int appointmentId) async {
    final data = await _request(
      'GET',
      '/api/appointments/$appointmentId/medical-record',
      token: _token,
    );
    return MedicalRecord.fromJson(data['record'] as Map<String, dynamic>);
  }

  Future<void> rateAppointment(int appointmentId, int stars) async {
    final token = _token;
    final revision = _revision;
    final data = await _request(
      'PUT',
      '/api/appointments/$appointmentId/rating',
      token: token,
      body: {'stars': stars},
    );
    if (token != _token) return;
    if (revision == _revision) {
      _applySnapshot(data);
    } else {
      await refresh();
    }
  }

  Future<void> updateProfile({
    required String fullName,
    required String phone,
    required String gender,
    required String dateOfBirth,
    required String address,
  }) async {
    final token = _token;
    final data = await _request(
      'PATCH',
      '/api/profile',
      token: token,
      body: {
        'fullName': fullName,
        'phone': phone,
        'gender': gender,
        'dateOfBirth': dateOfBirth,
        'address': address,
      },
    );
    if (token == _token) {
      _patient = _readPatient(data);
      _revision++;
    }
  }

  void _applySnapshot(Map<String, dynamic> data) {
    final patient = _readPatient(data);
    final doctors = (data['doctors'] as List)
        .cast<Map<String, dynamic>>()
        .map(Doctor.fromJson)
        .toList(growable: false);
    final appointments = _readAppointments(data);
    final specialties = List<String>.unmodifiable(data['specialties'] as List);
    _patient = patient;
    _doctors = List.unmodifiable(doctors);
    _appointments = appointments;
    _specialties = specialties;
    _revision++;
  }

  Patient _readPatient(Map<String, dynamic> data) =>
      Patient.fromJson(data['patient'] as Map<String, dynamic>);

  List<Appointment> _readAppointments(Map<String, dynamic> data) =>
      List.unmodifiable(
        (data['appointments'] as List).cast<Map<String, dynamic>>().map(
          Appointment.fromJson,
        ),
      );

  String _isoDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    String? token,
    Map<String, Object>? body,
    Map<String, String>? query,
  }) async {
    if (!_baseUri.hasAuthority ||
        (_baseUri.scheme != 'https' &&
            !(kDebugMode && _baseUri.scheme == 'http'))) {
      throw const ClinicException('Chưa cấu hình địa chỉ máy chủ hợp lệ');
    }

    const timeout = Duration(seconds: 15);
    final url = _baseUri.resolve(path).replace(queryParameters: query);
    try {
      final request = await _client.openUrl(method, url).timeout(timeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(
        timeout,
        onTimeout: () {
          request.abort();
          throw TimeoutException('Clinic API response');
        },
      );
      final raw = await utf8.decoder.bind(response).join().timeout(timeout);
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = data['message'];
        throw ClinicException(
          message is String ? message : 'Máy chủ gặp lỗi. Vui lòng thử lại.',
          status: response.statusCode,
        );
      }
      return data;
    } on IOException {
      throw const ClinicException(
        'Không kết nối được với máy chủ. Vui lòng thử lại.',
      );
    } on TimeoutException {
      throw const ClinicException(
        'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      );
    } on FormatException {
      throw const ClinicException('Máy chủ trả về dữ liệu không hợp lệ');
    }
  }
}
