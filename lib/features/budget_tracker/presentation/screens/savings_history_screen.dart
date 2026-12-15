import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../domain/entities/category_envelope.dart';
import '../../domain/entities/savings_entry.dart';
import '../providers/budget_providers.dart';

class SavingsHistoryScreen extends ConsumerWidget {
  const SavingsHistoryScreen({super.key});

  Future<void> _openDepositModal(BuildContext context, WidgetRef ref) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Setor Tabungan Manual'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Nominal Setoran (Rp)',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (Opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final amount = CurrencyFormatter.parseToInt(amountCtrl.text);
                if (amount <= 0) return;
                try {
                  await ref
                      .read(budgetRepositoryProvider)
                      .addManualSavingsTransaction(
                        isDeposit: true,
                        amount: amount,
                        note: noteCtrl.text,
                      );
                  refreshAllBudgetProviders(ref);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx)
                        .showSnackBar(SnackBar(content: Text('$e')));
                  }
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      );
    } finally {
      amountCtrl.dispose();
      noteCtrl.dispose();
    }
  }

  Future<void> _openTwoStepWithdrawModal(
    BuildContext context,
    WidgetRef ref,
    List<CategoryEnvelope> envelopes,
    int currentBalance,
  ) async {
    if (currentBalance <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Saldo tabungan masih Rp 0, belum ada dana yang bisa ditarik.',
          ),
        ),
      );
      return;
    }

    final activePosList = envelopes
        .where((e) => !e.isArchived && !e.isMonthly)
        .toList();
    if (activePosList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Buat minimal 1 Pos Harian terlebih dahulu sebelum menarik dana tabungan manual.',
          ),
        ),
      );
      return;
    }

    int step = 1;
    CategoryEnvelope? selectedPos;
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool submitting = false;

    try {
      final didWithdraw = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final nominal = CurrencyFormatter.parseToInt(amountCtrl.text);
            final canSubmit =
                selectedPos != null &&
                nominal > 0 &&
                nominal <= currentBalance &&
                !submitting;

            return AlertDialog(
              title: Row(
                children: [
                  if (step == 2)
                    IconButton(
                      onPressed: () => setDialogState(() => step = 1),
                      icon: const Icon(Icons.arrow_back_rounded),
                      tooltip: 'Ganti Pos Anggaran',
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step == 1 ? 'Langkah 1 dari 2' : 'Langkah 2 dari 2',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF10B981),
                          ),
                        ),
                        Text(
                          step == 1
                              ? 'Pilih Pos Tujuan Penarikan'
                              : 'Nominal Penarikan Tabungan',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: step == 1
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilih Pos Anggaran yang akan tercatat minus dari tabungan:',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ...activePosList.map((pos) {
                              final color = CategoryVisualHelper.parseHexColor(
                                pos.colorHex,
                              );
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    setDialogState(() {
                                      selectedPos = pos;
                                      step = 2;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white.withValues(
                                                alpha: 0.1,
                                              )
                                            : const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 17,
                                          backgroundColor: color.withValues(
                                            alpha: 0.16,
                                          ),
                                          child: Icon(
                                            CategoryVisualHelper.getIcon(
                                              pos.iconName,
                                            ),
                                            size: 18,
                                            color: color,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                pos.categoryName,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                'Sisa Pos: ${CurrencyFormatter.formatRupiah(pos.remainingAmount)}',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(Icons.chevron_right_rounded),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.account_balance_wallet_rounded,
                                    color: Color(0xFFEF4444),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Pos Tujuan: ${selectedPos!.categoryName}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          'Saldo Tabungan: ${CurrencyFormatter.formatRupiah(currentBalance)}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: amountCtrl,
                              autofocus: true,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                ThousandsSeparatorInputFormatter(),
                              ],
                              onChanged: (_) => setDialogState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Nominal Penarikan (Rp)',
                                prefixText: 'Rp ',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            if (nominal > currentBalance)
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text(
                                  'Nominal melebihi saldo tabungan tersedia.',
                                  style: TextStyle(
                                    color: Color(0xFFEF4444),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: noteCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Catatan (Opsional)',
                                hintText: 'Contoh: Tambahan kebutuhan mendadak',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Batal'),
                ),
                if (step == 2)
                  FilledButton(
                    onPressed: !canSubmit
                        ? null
                        : () async {
                            setDialogState(() => submitting = true);
                            try {
                              await ref
                                  .read(budgetRepositoryProvider)
                                  .addManualSavingsTransaction(
                                    isDeposit: false,
                                    amount: nominal,
                                    targetCategoryId: selectedPos!.categoryId,
                                    targetCategoryName:
                                        selectedPos!.categoryName,
                                    note: noteCtrl.text,
                                  );
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            } catch (e) {
                              if (ctx.mounted) {
                                setDialogState(() => submitting = false);
                                ScaffoldMessenger.of(
                                  ctx,
                                ).showSnackBar(SnackBar(content: Text('$e')));
                              }
                            }
                          },
                    child: Text(submitting ? 'Memproses...' : 'Tarik Dana'),
                  ),
              ],
            );
          },
        ),
      );
      if (didWithdraw == true) refreshAllBudgetProviders(ref);
    } finally {
      amountCtrl.dispose();
      noteCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashAsync = ref.watch(dashboardProvider);
    final historyAsync = ref.watch(savingsHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Buku Besar Tabungan')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                color: const Color(0xFF065F46),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Saldo Tabungan Terkumpul',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dashAsync.maybeWhen(
                          data: (d) => CurrencyFormatter.formatRupiah(
                            d.totalSavingsBalance,
                          ),
                          orElse: () => 'Memuat...',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF065F46),
                            ),
                            onPressed: () => _openDepositModal(context, ref),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Setor Manual'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                            ),
                            onPressed: dashAsync.maybeWhen(
                              data: (d) =>
                                  () => _openTwoStepWithdrawModal(
                                    context,
                                    ref,
                                    d.envelopes,
                                    d.totalSavingsBalance,
                                  ),
                              orElse: () => null,
                            ),
                            icon: const Icon(Icons.remove_rounded),
                            label: const Text('Tarik Dana'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Riwayat Mutasi Tabungan',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 10),
              historyAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error: $e'),
                data: (items) {
                  if (items.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'Belum ada mutasi tabungan. Sisa gaji yang belum dijatah akan otomatis masuk ke sini.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: items.map((entry) {
                      final label = switch (entry.type) {
                        SavingsEntryType.unallocatedAutoSave =>
                          'Auto Tabungan (Belum Dijatah)',
                        SavingsEntryType.autoRollover =>
                          'Sisa Jatah Pos Tidak Terpakai',
                        SavingsEntryType.manualDeposit => 'Setor Manual',
                        SavingsEntryType.manualWithdraw =>
                          entry.targetCategoryName != null
                              ? 'Tarik Dana → Pos ${entry.targetCategoryName}'
                              : 'Penarikan Tabungan',
                        SavingsEntryType.scheduledPayment =>
                          'Bayar Tagihan → ${entry.targetCategoryName ?? 'Bulanan'}',
                      };
                      final dateStr = entry.createdAt.length >= 10
                          ? entry.createdAt.substring(0, 10)
                          : (entry.createdAt.isEmpty ? '-' : entry.createdAt);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: entry.isCredit
                                ? Colors.green.shade50
                                : Colors.red.shade50,
                            child: Icon(
                              entry.isCredit
                                  ? Icons.arrow_downward_rounded
                                  : Icons.arrow_upward_rounded,
                              color: entry.isCredit
                                  ? Colors.green.shade700
                                  : Colors.red.shade700,
                            ),
                          ),
                          title: Text(
                            label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text('${entry.note ?? '-'} • $dateStr'),
                          trailing: Text(
                            '${entry.isCredit ? '+' : '-'} ${CurrencyFormatter.formatRupiah(entry.amount)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: entry.isCredit
                                  ? Colors.green.shade700
                                  : Colors.red.shade700,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
