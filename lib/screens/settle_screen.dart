import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/app_provider.dart';
import '../../models/models.dart';
import '../../widgets/common_widgets.dart';

class SettleScreen extends StatefulWidget {
  final FriendBalance? friendBalance;
  final String? groupId;

  const SettleScreen({super.key, this.friendBalance, this.groupId});

  @override
  State<SettleScreen> createState() => _SettleScreenState();
}

class _SettleScreenState extends State<SettleScreen> {
  PaymentMethod _method = PaymentMethod.bankTransfer;
  bool _done = false;
  bool _loading = false;

  Future<void> _settle() async {
    final provider = context.read<AppProvider>();
    if (widget.friendBalance == null) return;
    setState(() => _loading = true);
    await provider.settleUp(
      toUser: widget.friendBalance!.user,
      amount: widget.friendBalance!.balance.abs(),
      method: _method,
      groupId: widget.groupId,
    );
    setState(() { _loading = false; _done = true; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: _done ? _buildSuccess() : _buildForm(),
      ),
    );
  }

  Widget _buildSuccess() {
    final fb = widget.friendBalance;
    final amount = fb?.balance.abs() ?? 0;
    final isOwing = (fb?.balance ?? 0) < 0;
    final name = fb?.user.name.split(' ').first ?? 'them';

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88, height: 88,
            decoration: BoxDecoration(
              color: AppTheme.positiveBg,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.positive.withOpacity(0.25), width: 1.5),
            ),
            child: const Icon(Icons.check_rounded, color: AppTheme.positive, size: 40),
          ),
          const SizedBox(height: 20),
          Text('Payment sent!', style: AppTheme.headingMedium),
          const SizedBox(height: 8),
          Text(
            '\$${amount.toStringAsFixed(2)} ${isOwing ? 'sent to $name' : 'recorded from $name'}',
            style: AppTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),

          // Receipt card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              children: [
                _ReceiptRow(label: 'Amount', value: '\$${amount.toStringAsFixed(2)}'),
                const Divider(height: 20),
                _ReceiptRow(label: 'To', value: fb?.user.name ?? '—'),
                const Divider(height: 20),
                _ReceiptRow(label: 'Method', value: _method.label),
              ],
            ),
          ),

          const SizedBox(height: 32),
          PrimaryButton(label: 'Done', onTap: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  Widget _buildForm() {
    final fb = widget.friendBalance;
    final amount = fb?.balance.abs() ?? 0;
    final isOwing = (fb?.balance ?? 0) < 0;

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: AppTheme.textSecondary, size: 20),
              ),
              const Spacer(),
              Text('Settle Up',
                  style: AppTheme.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
              const Spacer(),
              const SizedBox(width: 36),
            ],
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),

                // Who + amount
                Row(
                  children: [
                    UserAvatar(
                      initials: fb?.user.initials ?? '??',
                      photoUrl: fb?.user.photoUrl,
                      size: 52,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fb?.user.name ?? '—',
                              style: AppTheme.bodyLarge.copyWith(
                                fontSize: 16, fontWeight: FontWeight.w600,
                              )),
                          const SizedBox(height: 3),
                          Text(isOwing ? 'You owe' : 'Owes you',
                              style: AppTheme.bodyMedium),
                        ],
                      ),
                    ),
                    Text(
                      '\$${amount.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                        color: isOwing ? AppTheme.negative : AppTheme.positive,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                // Payment method
                Text('PAYMENT METHOD', style: AppTheme.sectionTitle),
                const SizedBox(height: 10),

                ...PaymentMethod.values.map((m) {
                  final sel = m == _method;
                  return GestureDetector(
                    onTap: () => setState(() => _method = m),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFF202020) : const Color(0xFF181818),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: sel ? AppTheme.border : AppTheme.divider,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.label,
                                    style: AppTheme.bodyLarge.copyWith(
                                      fontSize: 14,
                                      color: sel ? AppTheme.textPrimary : AppTheme.textSecondary,
                                    )),
                                const SizedBox(height: 2),
                                Text(m.subtitle, style: AppTheme.labelSmall),
                              ],
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 20, height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: sel ? AppTheme.accent : AppTheme.border,
                                width: 2,
                              ),
                            ),
                            child: sel
                                ? Center(
                                    child: Container(
                                      width: 10, height: 10,
                                      decoration: const BoxDecoration(
                                        color: AppTheme.accent,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  );
                }),

                const SizedBox(height: 32),

                PrimaryButton(
                  label: isOwing
                      ? 'Send \$${amount.toStringAsFixed(2)}'
                      : 'Record \$${amount.toStringAsFixed(2)} received',
                  onTap: fb != null ? _settle : null,
                  loading: _loading,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  const _ReceiptRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: AppTheme.bodyMedium),
        const Spacer(),
        Text(value,
            style: AppTheme.bodyLarge.copyWith(
              fontSize: 14, fontWeight: FontWeight.w600,
            )),
      ],
    );
  }
}
