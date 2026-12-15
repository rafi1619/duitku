import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../domain/entities/active_cycle_dashboard.dart';
import '../../domain/entities/category_envelope.dart';
import '../providers/budget_providers.dart';
import '../widgets/monthly_obligations_section.dart';
import '../widgets/salary_input_dialog.dart';
import 'payday_settings_screen.dart';

class CycleAllocationScreen extends ConsumerStatefulWidget {
  final bool openCreateOnLoad;

  const CycleAllocationScreen({super.key, this.openCreateOnLoad = false});

  @override
  ConsumerState<CycleAllocationScreen> createState() =>
      _CycleAllocationScreenState();
}

class _CycleAllocationScreenState extends ConsumerState<CycleAllocationScreen> {
  bool _triggeredAutoCreate = false;

  Future<void> _openCreateOrEditPosDialog(
    ActiveCycleDashboard dash, {
    CategoryEnvelope? existing,
  }) async {
    if (!dash.isCycleConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange,
          content: Text('Pilih siklus gajian terlebih dahulu.'),
        ),
      );
      return;
    }

    if (!dash.hasSalary) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange,
          content: Text(
            'Input nominal gaji dulu lewat menu Input Nominal Gaji sebelum membuat pos anggaran.',
          ),
        ),
      );
      return;
    }

    final initialName = existing?.categoryName ?? '';
    final initialAmount =
        existing != null &&
            (existing.isMonthly
                    ? existing.monthlyAmount
                    : existing.allocatedAmount) >
                0
        ? CurrencyFormatter.formatNumber(
            existing.isMonthly
                ? existing.monthlyAmount
                : existing.allocatedAmount,
          )
        : '';
    final initialDueDay = existing?.dueDay?.toString() ?? '';
    var budgetType = existing?.budgetType ?? CategoryBudgetType.daily;
    var selectedIcon = existing?.iconName ?? 'restaurant';
    var selectedColor =
        existing?.colorHex ?? CategoryVisualHelper.availableColors.first;
    var submitting = false;

    await showDialog<void>(
      context: context,
      builder: (_) {
        return _PosDialogControllerHost(
          initialName: initialName,
          initialAmount: initialAmount,
          initialDueDay: initialDueDay,
          builder: (ctx, nameCtrl, allocCtrl, dueDayCtrl) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              final parsedDueDay = int.tryParse(dueDayCtrl.text.trim());
              final canSave =
                  !submitting &&
                  nameCtrl.text.trim().isNotEmpty &&
                  CurrencyFormatter.parseToInt(allocCtrl.text) > 0 &&
                  (budgetType != CategoryBudgetType.monthly ||
                      (parsedDueDay != null &&
                          parsedDueDay >= 1 &&
                          parsedDueDay <= 31));
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Text(
                  existing == null ? 'Buat Pos Anggaran' : 'Edit Pos Anggaran',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                content: SizedBox(
                  width: 440,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: nameCtrl,
                          autofocus: true,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Nama Pos Anggaran *',
                            hintText: 'Misal: Makan & Minum, Bensin, Cicilan',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: allocCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [ThousandsSeparatorInputFormatter()],
                          onChanged: (_) => setDialogState(() {}),
                          decoration: InputDecoration(
                            labelText: budgetType == CategoryBudgetType.monthly
                                ? 'Nominal Tagihan Bulanan (Rp) *'
                                : 'Nominal Jatah Harian (Rp) *',
                            prefixText: 'Rp ',
                            helperText: budgetType == CategoryBudgetType.monthly
                                ? 'Terpisah dari jatah harian • pembayaran diambil dari tabungan'
                                : 'Sisa belum dijatah: ${CurrencyFormatter.formatRupiah(dash.unallocatedIncome)}',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        if (budgetType == CategoryBudgetType.monthly) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: dueDayCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(2),
                            ],
                            onChanged: (_) => setDialogState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Tanggal Jatuh Tempo (1–31) *',
                              hintText: 'Contoh: 20',
                              helperText: 'Kalau bulan tidak punya tanggal tersebut, jatuh tempo di hari terakhir bulan itu.',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SegmentedButton<CategoryBudgetType>(
                          segments: const [
                            ButtonSegment(
                              value: CategoryBudgetType.daily,
                              label: Text('Harian'),
                            ),
                            ButtonSegment(
                              value: CategoryBudgetType.monthly,
                              label: Text('Bulanan'),
                            ),
                          ],
                          selected: {budgetType},
                          onSelectionChanged: (s) =>
                              setDialogState(() => budgetType = s.first),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Pilih Warna',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: CategoryVisualHelper.availableColors.map((
                            hex,
                          ) {
                            final color = CategoryVisualHelper.parseHexColor(
                              hex,
                            );
                            final isSelected = selectedColor == hex;
                            return InkWell(
                              onTap: () =>
                                  setDialogState(() => selectedColor = hex),
                              borderRadius: BorderRadius.circular(99),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: isSelected
                                      ? Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        )
                                      : null,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Pilih Ikon',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: CategoryVisualHelper.availableIcons.entries
                              .map((entry) {
                                final isSelected = selectedIcon == entry.key;
                                return InkWell(
                                  onTap: () => setDialogState(
                                    () => selectedIcon = entry.key,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFF10B981)
                                                .withValues(alpha: 0.2)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected
                                            ? const Color(0xFF10B981)
                                            : Colors.grey.withValues(
                                                alpha: 0.3,
                                              ),
                                      ),
                                    ),
                                    child: Icon(entry.value, size: 20),
                                  ),
                                );
                              })
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  if (existing != null)
                    TextButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              var dialogClosed = false;
                              setDialogState(() => submitting = true);
                              try {
                                await ref
                                    .read(budgetRepositoryProvider)
                                    .deleteCategory(existing.categoryId);
                                refreshAllBudgetProviders(ref);
                                if (ctx.mounted) {
                                  dialogClosed = true;
                                  Navigator.of(ctx).pop();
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
                                if (ctx.mounted && !dialogClosed) {
                                  setDialogState(() => submitting = false);
                                }
                              }
                            },
                      child: const Text(
                        'Hapus',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  TextButton(
                    onPressed: submitting
                        ? null
                        : () => Navigator.of(ctx).pop(),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: !canSave
                        ? null
                        : () async {
                            var dialogClosed = false;
                            final name = nameCtrl.text.trim();
                            final alloc = CurrencyFormatter.parseToInt(
                              allocCtrl.text,
                            );
                            final dueDay = int.tryParse(dueDayCtrl.text.trim());

                            setDialogState(() => submitting = true);
                            try {
                              final repo = ref.read(budgetRepositoryProvider);
                              if (existing == null) {
                                await repo.createCategory(
                                  name: name,
                                  budgetType: budgetType,
                                  iconName: selectedIcon,
                                  colorHex: selectedColor,
                                  amount: alloc,
                                  dueDay:
                                      budgetType == CategoryBudgetType.monthly
                                      ? dueDay
                                      : null,
                                );
                              } else {
                                await repo.updateCategory(
                                  categoryId: existing.categoryId,
                                  name: name,
                                  budgetType: budgetType,
                                  iconName: selectedIcon,
                                  colorHex: selectedColor,
                                  amount: alloc,
                                  dueDay:
                                      budgetType == CategoryBudgetType.monthly
                                      ? dueDay
                                      : null,
                                );
                              }
                              refreshAllBudgetProviders(ref);
                              if (ctx.mounted) {
                                dialogClosed = true;
                                Navigator.of(ctx).pop();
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
                              if (ctx.mounted && !dialogClosed) {
                                setDialogState(() => submitting = false);
                              }
                            }
                          },
                    child: Text(submitting ? 'Menyimpan...' : 'Simpan Pos'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashAsync = ref.watch(dashboardProvider);

    return dashAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Error: $e'))),
      data: (dash) {
        final dailyEnvelopes = dash.dailyEnvelopes
            .where((item) => !item.isArchived)
            .toList();
        final monthlyEnvelopes = dash.monthlyEnvelopes
            .where((item) => !item.isArchived)
            .toList();

        if (widget.openCreateOnLoad &&
            !_triggeredAutoCreate &&
            dash.isCycleConfigured &&
            dash.hasSalary) {
          _triggeredAutoCreate = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openCreateOrEditPosDialog(dash);
          });
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Pos Anggaran'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  onPressed: (dash.isCycleConfigured && dash.hasSalary)
                      ? () => _openCreateOrEditPosDialog(dash)
                      : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah Pos'),
                ),
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (!dash.isCycleConfigured)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Pilih siklus gajian dulu sebelum membuat pos anggaran.',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PaydaySettingsScreen(),
                              ),
                            ),
                            child: const Text('Pilih Siklus'),
                          ),
                        ],
                      ),
                    )
                  else if (!dash.hasSalary)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Nominal gaji siklus ini belum diisi. Isi gaji dulu lewat popup Input Nominal Gaji.',
                              style: TextStyle(fontSize: 13),
                            ),
                          ),
                          FilledButton(
                            onPressed: () =>
                                showSalaryInputDialog(context, dash),
                            child: const Text('Input Gaji'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dash.cycleLabel,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Total Dana: ${CurrencyFormatter.formatRupiah(dash.totalIncome)}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Sisa Belum Dijatah (Masuk Tabungan): ${CurrencyFormatter.formatRupiah(dash.unallocatedIncome)}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF10B981),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  showSalaryInputDialog(context, dash),
                              icon: const Icon(Icons.edit_rounded, size: 16),
                              label: const Text('Ubah Gaji'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Pos Harian • Jatah dari Gaji',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (dailyEnvelopes.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              const Text(
                                'Belum ada pos harian. Nominal pos harian akan mengurangi sisa gaji yang masuk tabungan.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: () =>
                                    _openCreateOrEditPosDialog(dash),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('Buat Pos Anggaran Pertama'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...dailyEnvelopes.map((env) {
                        final color = CategoryVisualHelper.parseHexColor(
                          env.colorHex,
                        );
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: color.withValues(alpha: 0.16),
                              child: Icon(
                                CategoryVisualHelper.getIcon(env.iconName),
                                color: color,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              env.categoryName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              'Jatah: ${CurrencyFormatter.formatRupiah(env.allocatedAmount)} • Terpakai: ${CurrencyFormatter.formatRupiah(env.spentAmount)}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Edit Pos & Anggaran',
                              onPressed: () => _openCreateOrEditPosDialog(
                                dash,
                                existing: env,
                              ),
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: 12),
                    MonthlyObligationsSection(
                      obligations: monthlyEnvelopes,
                      savingsBalance: dash.totalSavingsBalance,
                      onEdit: (env) =>
                          _openCreateOrEditPosDialog(dash, existing: env),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

typedef _PosDialogContentBuilder = Widget Function(
  BuildContext context,
  TextEditingController nameController,
  TextEditingController amountController,
  TextEditingController dueDayController,
);

class _PosDialogControllerHost extends StatefulWidget {
  final String initialName;
  final String initialAmount;
  final String initialDueDay;
  final _PosDialogContentBuilder builder;

  const _PosDialogControllerHost({
    required this.initialName,
    required this.initialAmount,
    required this.initialDueDay,
    required this.builder,
  });

  @override
  State<_PosDialogControllerHost> createState() =>
      _PosDialogControllerHostState();
}

class _PosDialogControllerHostState extends State<_PosDialogControllerHost> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _dueDayController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _amountController = TextEditingController(text: widget.initialAmount);
    _dueDayController = TextEditingController(text: widget.initialDueDay);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _dueDayController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _nameController,
    _amountController,
    _dueDayController,
  );
}
