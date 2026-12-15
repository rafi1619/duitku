import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/makeup_savings_item.dart';
import '../../domain/entities/makeup_savings_summary.dart';
import '../providers/budget_providers.dart';
import 'payday_settings_screen.dart';

class MakeupSavingsScreen extends ConsumerWidget {
  const MakeupSavingsScreen({super.key});

  Future<void> _editWeeklyContribution(
    BuildContext context,
    WidgetRef ref,
    int currentAmount,
  ) async {
    var amount = currentAmount;
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Sisihan Makeup Mingguan'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  initialValue: currentAmount > 0
                      ? CurrencyFormatter.formatNumber(currentAmount)
                      : '',
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                  onChanged: (value) => setDialogState(
                    () => amount = CurrencyFormatter.parseToInt(value),
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Sisihkan setiap minggu (Rp)',
                    prefixText: 'Rp ',
                    helperText:
                        'Isi 0 untuk menghentikan sisihan minggu berikutnya.',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Kalau minggu ini belum ada sisihan, nominal baru langsung '
                  'dipakai. Kalau sudah, nominal baru mulai berlaku minggu depan.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Sisihan aktual dibatasi oleh sisa gaji setelah jatah harian '
                  'dan tagihan bulanan.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: amount < 0
                  ? null
                  : () => Navigator.of(dialogContext).pop(amount),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;

    try {
      await ref
          .read(budgetRepositoryProvider)
          .setMakeupWeeklyContribution(amount: result);
      refreshAllBudgetProviders(ref);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sisihan Makeup mingguan diperbarui.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _purchaseItem(
    BuildContext context,
    WidgetRef ref,
    MakeupSavingsItem item,
    int balance,
  ) async {
    var amount = 0;
    var note = '';
    final result = await showDialog<_MakeupPurchaseDraft>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Catat Pembelian ${item.name}'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  keyboardType: TextInputType.number,
                  inputFormatters: [ThousandsSeparatorInputFormatter()],
                  onChanged: (value) => setDialogState(
                    () => amount = CurrencyFormatter.parseToInt(value),
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Harga pembelian (Rp)',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  onChanged: (value) => note = value,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Saldo Makeup: ${CurrencyFormatter.formatRupiah(balance)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: amount <= 0 || amount > balance
                  ? null
                  : () => Navigator.of(dialogContext)
                        .pop(_MakeupPurchaseDraft(amount: amount, note: note)),
              child: const Text('Potong Saldo'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;

    try {
      await ref
          .read(budgetRepositoryProvider)
          .purchaseMakeupItem(
            itemName: item.name,
            amount: result.amount,
            note: result.note,
          );
      ref.invalidate(makeupSavingsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${item.name} dipotong dari tabungan Makeup.'),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _editMakeupItem(
    BuildContext context,
    WidgetRef ref, {
    MakeupSavingsItem? item,
  }) async {
    var name = item?.name ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            item == null ? 'Tambah Perlengkapan' : 'Ubah Perlengkapan',
          ),
          content: SizedBox(
            width: 380,
            child: TextFormField(
              initialValue: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (value) => setDialogState(() => name = value),
              decoration: const InputDecoration(
                labelText: 'Nama perlengkapan',
                hintText: 'Contoh: Bedak, parfum, skincare',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: name.trim().isEmpty
                  ? null
                  : () => Navigator.of(dialogContext).pop(name.trim()),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;

    try {
      final repository = ref.read(budgetRepositoryProvider);
      if (item == null) {
        await repository.createMakeupItem(name: result);
      } else {
        await repository.updateMakeupItem(id: item.id, name: result);
      }
      ref.invalidate(makeupItemsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              item == null ? 'Perlengkapan ditambahkan.' : 'Nama diperbarui.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _deleteMakeupItem(
    BuildContext context,
    WidgetRef ref,
    MakeupSavingsItem item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Perlengkapan?'),
        content: Text(
          '"${item.name}" dihapus dari daftar. Riwayat pembeliannya tetap ada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(budgetRepositoryProvider).deleteMakeupItem(id: item.id);
      ref.invalidate(makeupItemsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perlengkapan dihapus dari daftar.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Widget _makeupItemCard(
    BuildContext context,
    WidgetRef ref,
    MakeupSavingsItem item,
    int balance,
  ) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.face_retouching_natural_rounded),
        ),
        title: Text(item.name),
        subtitle: const Text('Catat pembelian dari saldo Makeup'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PopupMenuButton<String>(
              tooltip: 'Kelola perlengkapan',
              onSelected: (action) {
                if (action == 'edit') {
                  _editMakeupItem(context, ref, item: item);
                } else if (action == 'delete') {
                  _deleteMakeupItem(context, ref, item);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Ubah nama')),
                PopupMenuItem(value: 'delete', child: Text('Hapus')),
              ],
            ),
            const SizedBox(width: 4),
            FilledButton.tonal(
              onPressed: balance <= 0
                  ? null
                  : () => _purchaseItem(context, ref, item, balance),
              child: const Text('Beli'),
            ),
          ],
        ),
      ),
    );
  }

  String _monthLabel(String periodKey) {
    final parts = periodKey.split('-');
    if (parts.length != 2) return periodKey;
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final month = int.tryParse(parts[1]);
    if (month == null || month < 1 || month > 12) return periodKey;
    return '${months[month - 1]} ${parts[0]}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(makeupSavingsProvider);
    final itemsAsync = ref.watch(makeupItemsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tabungan Makeup')),
      body: summaryAsync.when(
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text('Gagal memuat tabungan: $error')),
        data: (summary) {
          if (!summary.isWeeklyIncome) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.event_repeat_rounded, size: 42),
                    const SizedBox(height: 12),
                    const Text(
                      'Tabungan Makeup khusus untuk siklus pendapatan mingguan.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PaydaySettingsScreen(),
                        ),
                      ),
                      child: const Text('Atur Siklus Mingguan'),
                    ),
                  ],
                ),
              ),
            );
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: const Color(0xFF0F172A),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Saldo Tabungan Makeup',
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            CurrencyFormatter.formatRupiah(summary.balance),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _MonthMetric(
                                  label: 'Disisihkan bulan ini',
                                  value: summary.currentMonthContributed,
                                  color: const Color(0xFF6EE7B7),
                                ),
                              ),
                              Expanded(
                                child: _MonthMetric(
                                  label: 'Pembelian bulan ini',
                                  value: summary.currentMonthSpent,
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.savings_outlined),
                      ),
                      title: const Text('Sisihan otomatis per minggu'),
                      subtitle: Text(
                        summary.weeklyContributionAmount == 0
                            ? 'Belum diatur'
                            : CurrencyFormatter.formatRupiah(
                                summary.weeklyContributionAmount,
                              ),
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _editWeeklyContribution(
                        context,
                        ref,
                        summary.weeklyContributionAmount,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Perlengkapan Makeup',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _editMakeupItem(context, ref),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Tambah'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  itemsAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, _) => Text(
                      'Gagal memuat perlengkapan: $error',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    data: (items) => items.isEmpty
                        ? const Card(
                            child: ListTile(
                              leading: Icon(
                                Icons.face_retouching_natural_rounded,
                              ),
                              title: Text('Belum ada perlengkapan'),
                              subtitle: Text(
                                'Tambahkan sendiri barang yang ingin ditabung.',
                              ),
                            ),
                          )
                        : Column(
                            children: items
                                .map(
                                  (item) => _makeupItemCard(
                                    context,
                                    ref,
                                    item,
                                    summary.balance,
                                  ),
                                )
                                .toList(),
                          ),
                  ),
                  if (summary.monthlySummaries.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Rekap Bulanan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...summary.monthlySummaries.map(
                      (month) => Card(
                        child: ListTile(
                          title: Text(_monthLabel(month.periodKey)),
                          subtitle: Text(
                            'Sisihan ${CurrencyFormatter.formatRupiah(month.contributed)} '
                            '• Pembelian ${CurrencyFormatter.formatRupiah(month.spent)}',
                          ),
                          trailing: Text(
                            '${month.netChange >= 0 ? '+' : '-'}${CurrencyFormatter.formatRupiah(month.netChange.abs())}',
                            style: TextStyle(
                              color: month.netChange >= 0
                                  ? Colors.green
                                  : Colors.redAccent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (summary.entries.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Riwayat Tabungan Makeup',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...summary.entries.map((entry) => _entryTile(entry)),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _entryTile(MakeupSavingsEntry entry) {
    final isContribution =
        entry.type == MakeupSavingsTransactionType.weeklyContribution;
    final date = entry.createdAt.length >= 10
        ? entry.createdAt.substring(0, 10)
        : entry.createdAt;
    return Card(
      child: ListTile(
        leading: Icon(
          isContribution ? Icons.south_west_rounded : Icons.north_east_rounded,
          color: isContribution ? Colors.green : Colors.redAccent,
        ),
        title: Text(
          isContribution
              ? 'Sisihan mingguan'
              : 'Pembelian ${entry.itemName ?? 'Makeup'}',
        ),
        subtitle: Text('${entry.note ?? _monthLabel(entry.periodKey)} • $date'),
        trailing: Text(
          '${isContribution ? '+' : '-'} ${CurrencyFormatter.formatRupiah(entry.amount)}',
          style: TextStyle(
            color: isContribution ? Colors.green : Colors.redAccent,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _MonthMetric extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _MonthMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
      const SizedBox(height: 3),
      Text(
        CurrencyFormatter.formatRupiah(value),
        style: TextStyle(color: color, fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class _MakeupPurchaseDraft {
  final int amount;
  final String note;

  const _MakeupPurchaseDraft({required this.amount, required this.note});
}
