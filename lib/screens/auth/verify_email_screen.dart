import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../widgets/common_widgets.dart';

/// Shown to email + password accounts until they click the verification link.
/// Verified email is what lets the app link ghosts to the right person.
class VerifyEmailScreen extends StatelessWidget {
  const VerifyEmailScreen({super.key});

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: AppTheme.bodyMedium),
        backgroundColor: AppTheme.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _check(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final verified = await provider.checkEmailVerified();
    if (!context.mounted || verified) return;
    _snack(context, provider.error ?? 'Not verified yet. Open the link in the email, then try again.');
    provider.clearError();
  }

  Future<void> _resend(BuildContext context) async {
    final provider = context.read<AppProvider>();
    final ok = await provider.resendVerification();
    if (!context.mounted) return;
    _snack(context, ok ? 'Verification email sent' : (provider.error ?? 'Could not send email'));
    provider.clearError();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final email = provider.pendingVerificationEmail ?? 'your email';
    final linkStyle = AppTheme.bodyMedium.copyWith(
      color: AppTheme.textPrimary,
      fontWeight: FontWeight.w600,
    );

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Text('Verify your email', style: AppTheme.headingLarge),
              const SizedBox(height: 12),
              Text(
                'We sent a link to $email. Open it, then come back and tap the button below.',
                style: AppTheme.bodyMedium,
              ),
              const SizedBox(height: 40),
              PrimaryButton(
                label: "I've verified",
                onTap: () => _check(context),
                loading: provider.isLoading,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: provider.isLoading ? null : () => _resend(context),
                    child: Text('Resend email', style: linkStyle),
                  ),
                  GestureDetector(
                    onTap: provider.isLoading ? null : provider.signOut,
                    child: Text('Use another account', style: linkStyle),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
