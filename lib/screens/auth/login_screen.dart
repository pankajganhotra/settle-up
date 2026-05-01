import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../widgets/common_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

enum _Step { phone, code }

class _LoginScreenState extends State<LoginScreen> {
  _Step _step = _Step.phone;

  final _phoneFormKey = GlobalKey<FormState>();
  final _codeFormKey = GlobalKey<FormState>();

  final _nameCtrl  = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _codeCtrl  = TextEditingController();

  String _submittedPhone = '';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_phoneFormKey.currentState!.validate()) return;
    final provider = context.read<AppProvider>();
    final phone = _phoneCtrl.text.trim();
    final ok = await provider.sendOtp(phone);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _submittedPhone = phone;
        _step = _Step.code;
      });
    } else if (provider.error != null) {
      _showError(provider.error!);
      provider.clearError();
    }
  }

  Future<void> _verifyCode() async {
    if (!_codeFormKey.currentState!.validate()) return;
    final provider = context.read<AppProvider>();
    final ok = await provider.verifyOtp(
      _codeCtrl.text.trim(),
      name: _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
    );
    if (!mounted) return;
    if (!ok && provider.error != null) {
      _showError(provider.error!);
      provider.clearError();
    }
  }

  Future<void> _resendCode() async {
    final provider = context.read<AppProvider>();
    final ok = await provider.sendOtp(_submittedPhone);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Code resent', style: AppTheme.bodyMedium),
          backgroundColor: AppTheme.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } else if (provider.error != null) {
      _showError(provider.error!);
      provider.clearError();
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: AppTheme.bodyMedium),
        backgroundColor: AppTheme.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Text('SettleUp',
                  style: AppTheme.headingLarge.copyWith(fontSize: 36)),
              const SizedBox(height: 8),
              Text(
                _step == _Step.phone
                    ? 'Sign in with your phone number'
                    : 'Enter the 6-digit code we sent to $_submittedPhone',
                style: AppTheme.bodyMedium,
              ),
              const SizedBox(height: 48),
              if (_step == _Step.phone)
                _buildPhoneForm(provider)
              else
                _buildCodeForm(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneForm(AppProvider provider) {
    return Form(
      key: _phoneFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            hint: 'Your name (new users)',
            controller: _nameCtrl,
            keyboardType: TextInputType.name,
          ),
          const SizedBox(height: 12),
          AppTextField(
            hint: '+1 415 555 0123',
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            validator: (v) {
              final s = v?.trim() ?? '';
              if (!s.startsWith('+') || s.length < 8) {
                return 'Enter phone in +country format';
              }
              return null;
            },
          ),
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'Send code',
            onTap: _sendCode,
            loading: provider.isLoading,
          ),
        ],
      ),
    );
  }

  Widget _buildCodeForm(AppProvider provider) {
    return Form(
      key: _codeFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            hint: '6-digit code',
            controller: _codeCtrl,
            keyboardType: TextInputType.number,
            validator: (v) {
              final s = v?.trim() ?? '';
              if (s.length != 6 || int.tryParse(s) == null) {
                return 'Enter the 6-digit code';
              }
              return null;
            },
          ),
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'Verify',
            onTap: _verifyCode,
            loading: provider.isLoading,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: provider.isLoading
                    ? null
                    : () {
                        setState(() {
                          _step = _Step.phone;
                          _codeCtrl.clear();
                        });
                      },
                child: Text(
                  'Change number',
                  style: AppTheme.bodyMedium.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              GestureDetector(
                onTap: provider.isLoading ? null : _resendCode,
                child: Text(
                  'Resend code',
                  style: AppTheme.bodyMedium.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
