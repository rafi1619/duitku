import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/active_cycle_dashboard.dart';
import '../providers/budget_providers.dart';

Future<bool> showSalaryInputDialog(
  BuildContext context,
  ActiveCycleDashboard dashboard,
) async {
  if (!dashboard.isCycleConfigured) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.orange,
        content: Text(
          'Pilih siklus gajian (Bulanan / Mingguan) terlebih dahulu sebelum mengisi nominal gaji.',
        ),
      ),
    );
    return false;
  }

  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _SalaryInputDialog(dashboard: dashboard),
  );
  return saved == true;
}

class _SalaryInputDialog extends ConsumerStatefulWidget {
  final ActiveCycleDashboard dashboard;

  const _SalaryInputDialog({required this.dashboard});

  @override
  ConsumerState<_SalaryInputDialog> createState() => _SalaryInputDialogState();
}

class _SalaryInputDialogState extends ConsumerState<_SalaryInputDialog> {
  late final TextEditingController _salaryCtrl;
  late final TextEditingController _extraCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _salaryCtrl = TextEditingController(
      text: widget.dashboard.salaryAmount > 0
          ? CurrencyFormatter.formatNumber(widget.dashboard.salaryAmount)
          : '',
    );
    _extraCtrl = TextEditingController(
      text: widget.dashboard.extraIncomeAmount > 0
          ? CurrencyFormatter.formatNumber(widget.dashboard.extraIncomeAmount)
          : '',
    );
  }

  @override
  void dispose() {
    _salaryCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final salary = CurrencyFormatter.parseToInt(_salaryCtrl.text);
    final extra = CurrencyFormatter.parseToInt(_extraCtrl.text);

    if (salary <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange,
          content: Text('Masukkan nominal gaji lebih dari Rp 0.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(budgetRepositoryProvider)
          .updateCycleSalary(
            cycleId: widget.dashboard.cycleId,
            salaryAmount: salary,
            extraIncomeAmount: extra,
          );
      refreshAllBudgetProviders(ref);
      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF059669),
            content: Text(
              'Nominal gaji ${CurrencyFormatter.formatRupiah(salary)} tersimpan!',
            ),
          ),
        );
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
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.payments_rounded, color: Color(0xFF10B981)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Input Nominal Gaji',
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
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981)
                      .withValues(alpha: isDark ? 0.14 : 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_repeat_rounded,
                      size: 18,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.dashboard.cycleLabel,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _salaryCtrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsSeparatorInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Nominal Gaji (Rp)',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _extraCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [ThousandsSeparatorInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Pemasukan Tambahan / Bonus (Opsional)',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Sisa gaji yang belum dibagikan ke pos anggaran otomatis masuk ke Tabungan.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _submit,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: Text(_saving ? 'Menyimpan...' : 'Simpan Gaji'),
        ),
      ],
    );
  }
}
