import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/active_cycle_dashboard.dart';
import '../providers/budget_providers.dart';

class PaydayConfirmDialog extends ConsumerStatefulWidget {
  final ActiveCycleDashboard dashboard;

  const PaydayConfirmDialog({super.key, required this.dashboard});

  @override
  ConsumerState<PaydayConfirmDialog> createState() =>
      _PaydayConfirmDialogState();
}

class _PaydayConfirmDialogState extends ConsumerState<PaydayConfirmDialog> {
  late final TextEditingController _salaryCtrl;
  bool _copyAllocations = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _salaryCtrl = TextEditingController(
      text: widget.dashboard.salaryAmount > 0
          ? CurrencyFormatter.formatNumber(widget.dashboard.salaryAmount)
          : '',
    );
  }

  @override
  void dispose() {
    _salaryCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final newSalary = CurrencyFormatter.parseToInt(_salaryCtrl.text);
    setState(() => _submitting = true);

    try {
      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final result = await ref
          .read(budgetRepositoryProvider)
          .confirmPaydayAndStartNewCycle(
            newSalaryAmount: newSalary,
            receivedDate: todayStr,
            copyPreviousAllocations: _copyAllocations,
          );
      refreshAllBudgetProviders(ref);
      if (mounted) {
        Navigator.of(context).pop(result);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red,
            content: Text('$e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remainingCash = widget.dashboard.totalRemainingCash > 0
        ? widget.dashboard.totalRemainingCash
        : 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.celebration_rounded, color: Color(0xFF10B981)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Konfirmasi Sudah Gajian',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981)
                      .withValues(alpha: isDark ? 0.14 : 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sisa Uang Siklus Lama -> Masuk Tabungan:',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      CurrencyFormatter.formatRupiah(remainingCash),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF10B981),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _salaryCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsSeparatorInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Nominal Gaji Siklus Baru (Rp)',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _copyAllocations,
                onChanged: (v) => setState(() => _copyAllocations = v ?? true),
                title: const Text(
                  'Salin jatah pos anggaran dari siklus lalu',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Selisih gaji yang tidak dijatahkan otomatis masuk Tabungan.',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _confirm,
          child: Text(_submitting ? 'Memproses...' : 'Perbarui Siklus'),
        ),
      ],
    );
  }
}
