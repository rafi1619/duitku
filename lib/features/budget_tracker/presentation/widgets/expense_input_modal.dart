import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../domain/entities/category_envelope.dart';
import '../providers/budget_providers.dart';
import '../screens/cycle_allocation_screen.dart';

class ExpenseInputModal extends ConsumerStatefulWidget {
  final List<CategoryEnvelope> envelopes;
  final int? preselectedCategoryId;

  const ExpenseInputModal({
    super.key,
    required this.envelopes,
    this.preselectedCategoryId,
  });

  static Future<void> show(
    BuildContext context, {
    required List<CategoryEnvelope> envelopes,
    int? preselectedCategoryId,
  }) {
    if (ResponsiveLayout.isDesktopWeb(context)) {
      return showDialog(
        context: context,
        builder: (_) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ExpenseInputModal(
              envelopes: envelopes,
              preselectedCategoryId: preselectedCategoryId,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: ExpenseInputModal(
          envelopes: envelopes,
          preselectedCategoryId: preselectedCategoryId,
        ),
      ),
    );
  }

  @override
  ConsumerState<ExpenseInputModal> createState() => _ExpenseInputModalState();
}

class _ExpenseInputModalState extends ConsumerState<ExpenseInputModal> {
  int _step = 1;
  int? _selectedCategoryId;
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final FocusNode _amountFocusNode = FocusNode();
  DateTime _spentDate = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.preselectedCategoryId;
    if (_selectedCategoryId != null) {
      _step = 2;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _amountFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _amountFocusNode.dispose();
    super.dispose();
  }

  CategoryEnvelope? get _selectedEnvelope {
    if (_selectedCategoryId == null) return null;
    for (final env in widget.envelopes) {
      if (env.categoryId == _selectedCategoryId) return env;
    }
    return null;
  }

  String _formatDateIso(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  void _selectEnvelope(CategoryEnvelope env) {
    setState(() {
      _selectedCategoryId = env.categoryId;
      _step = 2;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _amountFocusNode.requestFocus();
    });
  }

  void _addQuickAmount(int delta) {
    final current = CurrencyFormatter.parseToInt(_amountController.text);
    final updated = current + delta;
    _amountController.text = CurrencyFormatter.formatNumber(updated);
    setState(() {});
  }

  Future<void> _saveExpense() async {
    final categoryId = _selectedCategoryId;
    final amount = CurrencyFormatter.parseToInt(_amountController.text);

    if (categoryId == null || amount <= 0) return;

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(budgetRepositoryProvider);
      await repo.addExpense(
        categoryId: categoryId,
        amount: amount,
        note: _noteController.text,
        spentDate: _formatDateIso(_spentDate),
      );
      refreshAllBudgetProviders(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan pengeluaran: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildPosTile(CategoryEnvelope env, bool isDark) {
    final color = CategoryVisualHelper.parseHexColor(env.colorHex);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _selectEnvelope(env),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  CategoryVisualHelper.getIcon(env.iconName),
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      env.categoryName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${env.budgetTypeLabel} • Sisa ${CurrencyFormatter.formatRupiah(env.remainingAmount)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: env.remainingAmount < 0
                            ? const Color(0xFFEF4444)
                            : (isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepOne(
    BuildContext context,
    List<CategoryEnvelope> activeEnvelopes,
    bool isDark,
  ) {
    final dailyList = activeEnvelopes.where((e) => !e.isMonthly).toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Langkah 1 dari 2',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Pilih Pos Anggaran',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (dailyList.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.1)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 36,
                  color: Color(0xFF10B981),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Belum ada Pos Harian',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tagihan bulanan dibayar dari tabungan. Buat pos harian untuk mencatat pengeluaran siklus.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const CycleAllocationScreen(openCreateOnLoad: true),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Buat Pos Anggaran Sekarang'),
                ),
              ],
            ),
          )
        else ...[
          Text(
            'Pos Harian',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.teal.shade300 : Colors.teal.shade700,
            ),
          ),
          const SizedBox(height: 6),
          ...dailyList.map((e) => _buildPosTile(e, isDark)),
        ],
      ],
    );
  }

  Widget _buildStepTwo(
    BuildContext context,
    CategoryEnvelope selected,
    bool isDark,
  ) {
    final color = CategoryVisualHelper.parseHexColor(selected.colorHex);
    final currentAmount = CurrencyFormatter.parseToInt(_amountController.text);
    final canSubmit = currentAmount > 0 && !_isSaving;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => _step = 1),
              tooltip: 'Ganti Pos Anggaran',
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Langkah 2 dari 2',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  Text(
                    'Isi Nominal Pengeluaran',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.16 : 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(
                CategoryVisualHelper.getIcon(selected.iconName),
                color: color,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${selected.categoryName} (${selected.budgetTypeLabel})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      'Sisa Pos: ${CurrencyFormatter.formatRupiah(selected.remainingAmount)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _step = 1),
                child: const Text('Ganti'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _amountController,
          focusNode: _amountFocusNode,
          keyboardType: TextInputType.number,
          inputFormatters: [ThousandsSeparatorInputFormatter()],
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (canSubmit) _saveExpense();
          },
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          decoration: const InputDecoration(
            labelText: 'Nominal Pengeluaran (Rp)',
            prefixText: 'Rp ',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [5000, 10000, 20000, 50000, 100000].map((val) {
            return ActionChip(
              label: Text('+${CurrencyFormatter.formatNumber(val)}'),
              onPressed: () => _addQuickAmount(val),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _noteController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (canSubmit) _saveExpense();
                },
                decoration: const InputDecoration(
                  labelText: 'Catatan (Opsional)',
                  hintText: 'Contoh: Makan siang / Pertamax',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _spentDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) {
                  setState(() => _spentDate = picked);
                }
              },
              icon: const Icon(Icons.calendar_today_rounded, size: 16),
              label: Text(_formatDateIso(_spentDate).substring(5)),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            onPressed: canSubmit ? _saveExpense : null,
            icon: const Icon(Icons.check_circle_rounded),
            label: Text(
              _isSaving ? 'Menyimpan...' : 'OK • Simpan Pengeluaran',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeEnvelopes = widget.envelopes
        .where((e) => !e.isArchived)
        .toList();
    final selected = _selectedEnvelope;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: (_step == 2 && selected != null)
          ? _buildStepTwo(context, selected, isDark)
          : _buildStepOne(context, activeEnvelopes, isDark),
    );
  }
}
