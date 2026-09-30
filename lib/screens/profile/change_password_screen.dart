import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/models/api_response.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';

// Regex kiểm tra mật khẩu: ít nhất 1 chữ thường, 1 chữ hoa, 1 chữ số.
// (giống hệt reset_password_screen.dart)
final _passwordRegex = RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d).+$');

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      await ref.read(authNotifierProvider.notifier).changePassword(
            _currentPasswordCtrl.text,
            _newPasswordCtrl.text,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đổi mật khẩu thành công. Vui lòng đăng nhập lại.',
          ),
          backgroundColor: Color(0xFF5826A8),
        ),
      );
      // Không điều hướng thủ công — state auth vừa đổi sang false sẽ khiến
      // go_router redirect tự đưa người dùng về màn đăng nhập, giống hệt
      // luồng "Đăng xuất" trong profile_screen.dart.
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.friendlyMessage),
          backgroundColor: Colors.redAccent,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Có lỗi xảy ra, vui lòng thử lại.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: true,
        title: Text(
          'Đổi mật khẩu',
          style: GoogleFonts.baloo2(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1F2937),
          ),
        ),
      ),
      body: SafeArea(
        // Màn rộng: form căn giữa, tối đa 560px (mobile không đổi).
        child: MaxWidthBox(
          maxWidth: 560,
          child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldLabel('Mật khẩu hiện tại'),
                const SizedBox(height: 8),
                NeuTextField(
                  hint: 'Nhập mật khẩu hiện tại',
                  controller: _currentPasswordCtrl,
                  main: true,
                  obscureText: _obscureCurrent,
                  textInputAction: TextInputAction.next,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureCurrent
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: const Color(0xFF9CA3AF),
                      size: 20,
                    ),
                    onPressed: () =>
                        setState(() => _obscureCurrent = !_obscureCurrent),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Vui lòng nhập mật khẩu hiện tại';
                    }
                    return null;
                  },
                  style: GoogleFonts.inter(
                      fontSize: 14, color: const Color(0xFF1F2937)),
                  hintStyle: GoogleFonts.inter(
                      fontSize: 14, color: const Color(0xFFB8BEC8)),
                ),
                const SizedBox(height: 18),

                const _FieldLabel('Mật khẩu mới'),
                const SizedBox(height: 8),
                NeuTextField(
                  hint: 'Nhập mật khẩu mới',
                  controller: _newPasswordCtrl,
                  main: true,
                  obscureText: _obscureNew,
                  textInputAction: TextInputAction.next,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: const Color(0xFF9CA3AF),
                      size: 20,
                    ),
                    onPressed: () =>
                        setState(() => _obscureNew = !_obscureNew),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Vui lòng nhập mật khẩu mới';
                    }
                    if (v.length < 8 || v.length > 64) {
                      return 'Mật khẩu phải từ 8 đến 64 ký tự';
                    }
                    if (!_passwordRegex.hasMatch(v)) {
                      return 'Mật khẩu cần có chữ hoa, chữ thường và chữ số';
                    }
                    if (v == _currentPasswordCtrl.text) {
                      return 'Mật khẩu mới phải khác mật khẩu hiện tại';
                    }
                    return null;
                  },
                  style: GoogleFonts.inter(
                      fontSize: 14, color: const Color(0xFF1F2937)),
                  hintStyle: GoogleFonts.inter(
                      fontSize: 14, color: const Color(0xFFB8BEC8)),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text(
                    '8–64 ký tự, gồm chữ hoa, chữ thường và ít nhất 1 chữ số.',
                    style: GoogleFonts.inter(
                        fontSize: 11, color: const Color(0xFF9CA3AF)),
                  ),
                ),
                const SizedBox(height: 18),

                const _FieldLabel('Xác nhận mật khẩu mới'),
                const SizedBox(height: 8),
                NeuTextField(
                  hint: 'Nhập lại mật khẩu mới',
                  controller: _confirmPasswordCtrl,
                  main: true,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: const Color(0xFF9CA3AF),
                      size: 20,
                    ),
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Vui lòng xác nhận mật khẩu mới';
                    }
                    if (v != _newPasswordCtrl.text) {
                      return 'Mật khẩu xác nhận không khớp';
                    }
                    return null;
                  },
                  style: GoogleFonts.inter(
                      fontSize: 14, color: const Color(0xFF1F2937)),
                  hintStyle: GoogleFonts.inter(
                      fontSize: 14, color: const Color(0xFFB8BEC8)),
                ),
                const SizedBox(height: 28),

                NeuButton(
                  onPressed: _submit,
                  loading: _isSubmitting,
                  tone: NeuTones.violetPink,
                  height: 52,
                  semanticLabel: 'Đổi mật khẩu',
                  child: Text('Đổi mật khẩu', style: NeuText.button16Ink),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF374151),
      ),
    );
  }
}
