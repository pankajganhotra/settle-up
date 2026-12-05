import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../utils/email.dart';
import '../../widgets/common_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  /// false = sign in, true = create account.
  bool _creating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _google() async {
    final provider = context.read<AppProvider>();
    await provider.signInWithGoogle();
    if (!mounted) return;
    _reportError(provider);
  }

  Future<void> _submitEmail() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<AppProvider>();
    if (_creating) {
      await provider.signUpWithEmail(
        name: _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
      );
    } else {
      await provider.signInWithEmail(email: _emailCtrl.text, password: _passwordCtrl.text);
    }
    if (!mounted) return;
    _reportError(provider);
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtrl.text;
    if (!isValidEmail(email)) {
      _snack('Enter your email above first.');
      return;
    }
    final provider = context.read<AppProvider>();
    final ok = await provider.sendPasswordReset(email);
    if (!mounted) return;
    if (ok) {
      _snack('Password reset link sent to ${normalizeEmail(email)}');
    } else {
      _reportError(provider);
    }
  }

  void _reportError(AppProvider provider) {
    if (provider.error == null) return;
    _snack(provider.error!);
    provider.clearError();
  }

  void _snack(String msg) {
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
    final linkStyle = AppTheme.bodyMedium.copyWith(
      color: AppTheme.textPrimary,
      fontWeight: FontWeight.w600,
    );

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('SettleUp', maxLines: 1, softWrap: false, style: AppTheme.headingLarge.copyWith(fontSize: 36)),
                ),
                const SizedBox(height: 8),
                Text('Split expenses and settle up with friends', style: AppTheme.bodyMedium),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: provider.isLoading ? null : _google,
                    icon: Text('G',
                        style: AppTheme.bodyLarge.copyWith(fontWeight: FontWeight.w800, color: AppTheme.accent)),
                    label: const Text('Continue with Google'),
                  ),
                ),
                const SizedBox(height: 28),
                Row(children: [
                  const Expanded(child: Divider(color: AppTheme.divider)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('or use email', style: AppTheme.labelSmall),
                  ),
                  const Expanded(child: Divider(color: AppTheme.divider)),
                ]),
                const SizedBox(height: 28),
                if (_creating) ...[
                  AppTextField(
                    hint: 'Your name',
                    controller: _nameCtrl,
                    keyboardType: TextInputType.name,
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
                  ),
                  const SizedBox(height: 12),
                ],
                AppTextField(
                  hint: 'Email',
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => isValidEmail(v ?? '') ? null : 'Enter a valid email',
                ),
                const SizedBox(height: 12),
                AppTextField(
                  hint: 'Password',
                  controller: _passwordCtrl,
                  obscure: true,
                  validator: (v) => (v ?? '').length < 6 ? 'At least 6 characters' : null,
                ),
                if (!_creating)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: provider.isLoading ? null : _forgotPassword,
                      child: Text('Forgot password?', style: AppTheme.labelSmall),
                    ),
                  )
                else
                  const SizedBox(height: 16),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: _creating ? 'Create account' : 'Sign in',
                  onTap: _submitEmail,
                  loading: provider.isLoading,
                ),
                const SizedBox(height: 20),
                Center(
                  child: GestureDetector(
                    onTap: provider.isLoading ? null : () => setState(() => _creating = !_creating),
                    child: Text(
                      _creating ? 'Have an account? Sign in' : 'New here? Create an account',
                      style: linkStyle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
