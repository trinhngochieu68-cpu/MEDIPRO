import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/patient.dart';
import '../../services/clinic_service.dart';
import '../login/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color primaryColor = Color(0xFF2196F3);

  Future<void> _editProfile(Patient patient) async {
    final updated = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _EditProfileDialog(patient: patient),
    );
    if (updated != true || !mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã lưu thông tin cá nhân')));
  }

  Future<void> _deleteAccount() async {
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (deleted != true || !mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (context) => const LoginScreen()),
      (route) => false,
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Đã xóa tài khoản của bạn.')));
  }

  // Xử lý đăng xuất
  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Xác nhận đăng xuất'),
          content: const Text('Bạn có chắc chắn muốn đăng xuất không?'),
          actions: [
            // Nút hủy
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Hủy'),
            ),

            // Nút đăng xuất
            ElevatedButton(
              onPressed: () {
                // Xóa thông tin bệnh nhân đang đăng nhập
                unawaited(ClinicService.instance.logout());

                // Đóng hộp thoại và quay về LoginScreen
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Đăng xuất'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final patient = ClinicService.instance.currentPatient;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),
      appBar: AppBar(
        title: const Text('Thông tin cá nhân'),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: patient == null
          ? const Center(child: Text('Vui lòng đăng nhập để xem thông tin'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Ảnh đại diện
                  const CircleAvatar(
                    radius: 50,
                    backgroundColor: Color(0xFFE3F2FD),
                    child: Icon(Icons.person, size: 60, color: primaryColor),
                  ),

                  const SizedBox(height: 15),

                  // Họ tên
                  Text(
                    patient.fullName,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    patient.email,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),

                  const SizedBox(height: 25),

                  // Thông tin cá nhân
                  _buildInfoCard(
                    icon: Icons.phone,
                    title: 'Số điện thoại',
                    value: patient.phone,
                  ),

                  _buildInfoCard(
                    icon: Icons.wc,
                    title: 'Giới tính',
                    value: patient.gender.isEmpty
                        ? 'Chưa cập nhật'
                        : patient.gender,
                  ),

                  _buildInfoCard(
                    icon: Icons.cake,
                    title: 'Ngày sinh',
                    value: patient.dateOfBirth.isEmpty
                        ? 'Chưa cập nhật'
                        : patient.dateOfBirth,
                  ),

                  _buildInfoCard(
                    icon: Icons.location_on,
                    title: 'Địa chỉ',
                    value: patient.address.isEmpty
                        ? 'Chưa cập nhật'
                        : patient.address,
                  ),

                  const SizedBox(height: 15),

                  OutlinedButton.icon(
                    onPressed: () => _editProfile(patient),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Chỉnh sửa thông tin'),
                  ),

                  // Nút đăng xuất
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () => _logout(context),
                      icon: const Icon(Icons.logout),
                      label: const Text(
                        'Đăng xuất',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _deleteAccount,
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Xóa tài khoản'),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: primaryColor, size: 25),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  String _password = '';
  bool _deleting = false;
  String? _error;

  Future<void> _delete() async {
    if (_deleting || _password.trim().isEmpty) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await ClinicService.instance.deleteAccount(_password);
      if (mounted) Navigator.pop(context, true);
    } on ClinicException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _deleting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_deleting,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Xóa vĩnh viễn tài khoản?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tài khoản sẽ bị xóa vĩnh viễn. Các lịch hẹn sắp tới sẽ bị hủy '
              'và thông tin nhận dạng sẽ được gỡ khỏi lịch sử khám.',
            ),
            const SizedBox(height: 12),
            TextField(
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !_deleting,
              decoration: InputDecoration(
                labelText: 'Mật khẩu hiện tại',
                errorText: _error,
                errorMaxLines: 3,
              ),
              onChanged: (value) => setState(() {
                _password = value;
                _error = null;
              }),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _deleting ? null : () => Navigator.pop(context),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            onPressed: _deleting || _password.trim().isEmpty ? null : _delete,
            child: Text(_deleting ? 'Đang xóa…' : 'Xóa vĩnh viễn'),
          ),
        ],
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.patient});

  final Patient patient;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late String fullName = widget.patient.fullName;
  late String phone = widget.patient.phone;
  late String gender = widget.patient.gender;
  late String dateOfBirth = widget.patient.dateOfBirth;
  late String address = widget.patient.address;
  bool saving = false;
  String? errorMessage;

  Future<void> _save() async {
    setState(() {
      saving = true;
      errorMessage = null;
    });
    try {
      await ClinicService.instance.updateProfile(
        fullName: fullName,
        phone: phone,
        gender: gender,
        dateOfBirth: dateOfBirth,
        address: address,
      );
      if (mounted) Navigator.pop(context, true);
    } on ClinicException catch (error) {
      if (!mounted) return;
      setState(() {
        saving = false;
        errorMessage = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Chỉnh sửa thông tin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: fullName,
              enabled: !saving,
              decoration: const InputDecoration(labelText: 'Họ và tên'),
              onChanged: (value) => fullName = value,
            ),
            TextFormField(
              initialValue: phone,
              enabled: !saving,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Số điện thoại'),
              onChanged: (value) => phone = value,
            ),
            TextFormField(
              initialValue: gender,
              enabled: !saving,
              decoration: const InputDecoration(labelText: 'Giới tính'),
              onChanged: (value) => gender = value,
            ),
            TextFormField(
              initialValue: dateOfBirth,
              enabled: !saving,
              keyboardType: TextInputType.datetime,
              decoration: const InputDecoration(
                labelText: 'Ngày sinh',
                hintText: 'YYYY-MM-DD',
              ),
              onChanged: (value) => dateOfBirth = value,
            ),
            TextFormField(
              initialValue: address,
              enabled: !saving,
              decoration: const InputDecoration(labelText: 'Địa chỉ'),
              onChanged: (value) => address = value,
            ),
            if (errorMessage case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: saving ? null : _save,
            child: Text(saving ? 'Đang lưu...' : 'Lưu'),
          ),
        ],
      ),
    );
  }
}
