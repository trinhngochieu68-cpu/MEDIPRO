import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/clinic_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.initialEmail});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail.trim());
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  String? _requestedEmail;
  String? _error;
  bool _busy = false;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ClinicException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestCode(String email) => _run(() async {
    await ClinicService.instance.requestPasswordReset(email);
    if (!mounted) return;
    _code.clear();
    setState(() {
      _requestedEmail = email;
      _resendTimer?.cancel();
      _resendTimer = Timer(const Duration(minutes: 1), () {
        setState(() => _resendTimer = null);
      });
    });
  });

  void _submit() {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = _requestedEmail;
    if (email == null) {
      unawaited(_requestCode(_email.text.trim()));
      return;
    }
    unawaited(
      _run(() async {
        await ClinicService.instance.resetPassword(
          email: email,
          code: _code.text,
          password: _password.text,
        );
        if (mounted) Navigator.of(context).pop(email);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = _requestedEmail;
    final error = _error;
    return Scaffold(
      appBar: AppBar(title: const Text('Quên mật khẩu')),
      backgroundColor: const Color(0xFFF4F8FF),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (email == null) ...[
                const Text('Nhập email đã đăng ký tài khoản MEDIPRO.'),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (value) =>
                      RegExp(r'^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$')
                              .hasMatch(value!.trim()) &&
                          value.trim().length <= 254
                      ? null
                      : 'Vui lòng nhập email hợp lệ',
                ),
              ] else ...[
                Text(
                  'Nếu $email đã đăng ký, bạn sẽ nhận được mã qua email. '
                  'Mã có hiệu lực trong 10 phút. Hãy kiểm tra cả thư rác.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _code,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: const InputDecoration(labelText: 'Mã xác nhận'),
                  validator: (value) =>
                      value?.length == 6 ? null : 'Nhập đủ 6 chữ số',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
                  validator: (value) =>
                      value!.trim().isNotEmpty &&
                          value.length >= 8 &&
                          value.length <= 128
                      ? null
                      : 'Mật khẩu phải có từ 8 đến 128 ký tự',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmation,
                  enabled: !_busy,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Nhập lại mật khẩu mới',
                  ),
                  validator: (value) => value == _password.text
                      ? null
                      : 'Mật khẩu nhập lại không khớp',
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _busy || _resendTimer != null
                      ? null
                      : () => _requestCode(email),
                  child: Text(
                    _resendTimer != null
                        ? 'Có thể gửi lại mã sau 1 phút'
                        : 'Gửi lại mã',
                  ),
                ),
              ],
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? 'Đang xử lý…'
                      : email == null
                      ? 'Gửi mã xác nhận'
                      : 'Đổi mật khẩu',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
