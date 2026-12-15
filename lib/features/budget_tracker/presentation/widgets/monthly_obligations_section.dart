import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../domain/entities/category_envelope.dart';
import '../providers/budget_providers.dart';

class MonthlyObligationsSection extends StatelessWidget {
  final List<CategoryEnvelope> obligations;
  final int savingsBalance;
  final ValueChanged<CategoryEnvelope>? onEdit;

  const MonthlyObligationsSection({
    super.key,
    required this.obligations,
    required this.savingsBalance,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final active = obligations
        .where((item) => item.isMonthly && !item.isArchived)
        .toList();
    if (active.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Tagihan Bulanan • Dibayar dari Tabungan',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
        ...active.map(
          (item) => _MonthlyObligationCard(
            obligation: item,
            savingsBalance: savingsBalance,
            onEdit: onEdit == null ? null : () => onEdit!(item),
          ),
        ),
      ],
    );
  }
}

class _MonthlyObligationCard extends ConsumerStatefulWidget {
  final CategoryEnvelope obligation;
  final int savingsBalance;
  final VoidCallback? onEdit;

  const _MonthlyObligationCard({
    required this.obligation,
    required this.savingsBalance,
    this.onEdit,
  });

  @override
  ConsumerState<_MonthlyObligationCard> createState() =>
      _MonthlyObligationCardState();
}

class _MonthlyObligationCardState
    extends ConsumerState<_MonthlyObligationCard> {
  bool _paying = false;

  Future<void> _confirmPayment() async {
    final item = widget.obligation;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Pembayaran'),
        content: Text(
          'Bayar ${item.categoryName} sebesar '
          '${CurrencyFormatter.formatRupiah(item.monthlyAmount)} dari saldo tabungan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ya, Bayar'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() => _paying = true);
    try {
      await ref
          .read(budgetRepositoryProvider)
          .payMonthlyObligation(categoryId: item.categoryId);
      refreshAllBudgetProviders(ref);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${item.categoryName} sudah dibayar dari tabungan.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(deviceClockProvider);
    final item = widget.obligation;
    final dueDay = item.dueDay;
    final dueThisMonth = dueDay == null
        ? null
        : DateTime(now.year, now.month + 1, 0).day.clamp(1, dueDay).toInt();
    final isDue = dueThisMonth != null && now.day >= dueThisMonth;
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final isPaid = item.paidPeriodKey == monthKey;
    final enoughSavings = widget.savingsBalance >= item.monthlyAmount;
    final color = CategoryVisualHelper.parseHexColor(item.colorHex);

    final status = dueDay == null
        ? 'Tanggal jatuh tempo belum diatur'
        : isPaid
        ? 'Sudah dibayar bulan ini'
        : isDue
        ? 'Belum dibayar • jatuh tempo tanggal $dueThisMonth'
        : 'Jatuh tempo tanggal $dueThisMonth';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.16),
                  child: Icon(
                    CategoryVisualHelper.getIcon(item.iconName),
                    color: color,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.categoryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        CurrencyFormatter.formatRupiah(item.monthlyAmount),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onEdit != null)
                  IconButton(
                    onPressed: widget.onEdit,
                    tooltip: 'Edit Tagihan',
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              status,
              style: TextStyle(
                color: isPaid
                    ? Colors.green
                    : isDue
                    ? Colors.orange.shade700
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (isDue && !isPaid && !enoughSavings) ...[
              const SizedBox(height: 4),
              Text(
                'Saldo tabungan kurang '
                '${CurrencyFormatter.formatRupiah(item.monthlyAmount - widget.savingsBalance)}',
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ],
            if (isDue && !isPaid && dueDay != null) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _paying || !enoughSavings ? null : _confirmPayment,
                icon: _paying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded),
                label: Text(_paying ? 'Memproses...' : 'Konfirmasi Bayar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
