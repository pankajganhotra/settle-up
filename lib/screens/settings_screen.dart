import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tvc_core/tvc_core.dart' show confirmDeleteAccount;
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';
import '../providers/app_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/currency_dropdown.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final user = provider.currentUser;
    final isDark = provider.themeMode == ThemeMode.dark;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── Header ───────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(Icons.arrow_back_ios_new_rounded,
                          color: AppTheme.textSecondary, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Text('Settings', style: AppTheme.headingLarge),
                  ],
                ),
              ),
            ),

            // ── Account ──────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ACCOUNT', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    _SettingsCard(
                      child: Row(
                        children: [
                          UserAvatar(
                            initials: user?.initials ?? '?',
                            photoUrl: user?.photoUrl,
                            size: 48,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.name ?? 'Unknown',
                                  style: AppTheme.bodyLarge
                                      .copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user?.email ?? '',
                                  style: AppTheme.bodyMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  (user?.phoneNumber ?? '').isEmpty
                                      ? 'No phone number'
                                      : user!.phoneNumber,
                                  style: AppTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit phone number',
                            icon: const Icon(Icons.edit_outlined,
                                color: AppTheme.textSecondary, size: 20),
                            onPressed: () => _editPhone(context, user?.phoneNumber ?? ''),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Preferences ──────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PREFERENCES', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    _SettingsCard(
                      child: Column(
                        children: [
                          // Theme toggle
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceAlt,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  isDark
                                      ? Icons.dark_mode_rounded
                                      : Icons.light_mode_rounded,
                                  color: AppTheme.textSecondary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Dark Mode',
                                        style: AppTheme.bodyLarge),
                                    Text(isDark ? 'On' : 'Off',
                                        style: AppTheme.bodyMedium),
                                  ],
                                ),
                              ),
                              Switch(
                                value: isDark,
                                onChanged: (_) =>
                                    context.read<AppProvider>().toggleTheme(),
                                thumbColor: WidgetStateProperty.all(
                                    isDark ? AppTheme.accent : AppTheme.textSecondary),
                                trackColor: WidgetStateProperty.all(
                                    isDark
                                        ? AppTheme.accent.withValues(alpha: 0.3)
                                        : AppTheme.surfaceAlt),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          // Default currency
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceAlt,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.currency_exchange_rounded,
                                  color: AppTheme.textSecondary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Default Currency',
                                        style: AppTheme.bodyLarge),
                                    Text(provider.defaultCurrency,
                                        style: AppTheme.bodyMedium),
                                  ],
                                ),
                              ),
                              CurrencyDropdown(
                                value: provider.defaultCurrency,
                                onChanged: (code) => context
                                    .read<AppProvider>()
                                    .setDefaultCurrency(code),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Legal ────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('LEGAL', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    _SettingsCard(
                      child: Column(
                        children: [
                          _ActionTile(
                            icon: Icons.privacy_tip_outlined,
                            label: 'Privacy Policy',
                            color: AppTheme.textSecondary,
                            onTap: () => _openUrl(context, _privacyUrl),
                          ),
                          const Divider(height: 20),
                          _ActionTile(
                            icon: Icons.description_outlined,
                            label: 'Terms of Service',
                            color: AppTheme.textSecondary,
                            onTap: () => _openUrl(context, _termsUrl),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── Danger zone ──────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ACCOUNT ACTIONS', style: AppTheme.sectionTitle),
                    const SizedBox(height: 10),
                    _SettingsCard(
                      child: Column(
                        children: [
                          _ActionTile(
                            icon: Icons.logout_rounded,
                            label: 'Sign Out',
                            color: AppTheme.negative,
                            onTap: () => _confirmSignOut(context),
                          ),
                          const Divider(height: 20),
                          _ActionTile(
                            icon: Icons.delete_forever_rounded,
                            label: 'Delete Account',
                            color: AppTheme.negative,
                            onTap: () => _confirmDeleteAccount(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 48)),
          ],
        ),
      ),
    );
  }

  Future<void> _editPhone(BuildContext context, String current) async {
    final ctrl = TextEditingController(text: current);
    final phone = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Phone number', style: AppTheme.headingMedium),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Optional, shown on your profile'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (phone == null || !context.mounted) return;
    await context.read<AppProvider>().setPhoneNumber(phone);
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title:
            Text('Sign out?', style: AppTheme.headingMedium),
        content: Text('You will need to log in again.',
            style: AppTheme.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: AppTheme.bodyMedium
                    .copyWith(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Sign Out',
                style: AppTheme.bodyMedium
                    .copyWith(color: AppTheme.negative)),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AppProvider>().signOut();
    }
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final confirmed = await confirmDeleteAccount(context,
        appName: 'Settle Up', what: 'profile, name and email');
    if (!confirmed || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<AppProvider>();
    try {
      await provider.deleteAccount();
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      final msg = e.code == 'requires-recent-login'
          ? 'For your security, sign out and sign back in, then try again.'
          : 'Could not delete account. Please try again.';
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final ok =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not open $url')));
    }
  }
}

const _privacyUrl = 'https://settle-up-fb6a2.web.app/privacy-policy.html';
const _termsUrl = 'https://settle-up-fb6a2.web.app/terms.html';

class _SettingsCard extends StatelessWidget {
  final Widget child;
  const _SettingsCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.paperShadow,
      ),
      child: child,
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Text(label, style: AppTheme.bodyLarge.copyWith(color: color)),
        ],
      ),
    );
  }
}
