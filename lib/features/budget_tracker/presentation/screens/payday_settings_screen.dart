import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/payday_settings.dart';
import '../providers/budget_providers.dart';

class PaydaySettingsScreen extends ConsumerStatefulWidget {
  const PaydaySettingsScreen({super.key});

  @override
  ConsumerState<PaydaySettingsScreen> createState() =>
      _PaydaySettingsScreenState();
}

class _PaydaySettingsScreenState extends ConsumerState<PaydaySettingsScreen> {
  PaydayMode _mode = PaydayMode.monthly;
  int _monthlyRangeStart = 20;
  int _monthlyRangeEnd = 23;
  int _weeklyPayday = 5;
  bool _initialized = false;
  bool _saving = false;

  Future<void> _save() async {
    if (_mode == PaydayMode.monthly && _monthlyRangeStart > _monthlyRangeEnd) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange,
          content: Text(
            'Tanggal awal tidak boleh lebih besar dari tanggal akhir.',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final settings = PaydaySettings(
        isConfigured: true,
        mode: _mode,
        monthlyRangeStart: _monthlyRangeStart,
        monthlyRangeEnd: _monthlyRangeEnd,
        weeklyPayday: _weeklyPayday,
      );
      await ref.read(budgetRepositoryProvider).updatePaydaySettings(settings);

      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        await ref
            .read(savedAccountsProvider.notifier)
            .updateMeta(uid: uid, cycleHint: settings.modeLabel);
      }

      refreshAllBudgetProviders(ref);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF059669),
            content: Text(
              'Siklus ${settings.modeLabel} tersimpan! Menu Input Nominal Gaji sekarang aktif.',
            ),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(paydaySettingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pilih Siklus Gajian')),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (settings) {
          if (!_initialized) {
            _mode = settings.mode;
            _monthlyRangeStart = settings.monthlyRangeStart;
            _monthlyRangeEnd = settings.monthlyRangeEnd;
            _weeklyPayday = settings.weeklyPayday;
            _initialized = true;
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: RadioGroup<PaydayMode>(
                groupValue: _mode,
                onChanged: (v) {
                  if (v != null) setState(() => _mode = v);
                },
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Card(
                      child: Column(
                        children: [
                          const RadioListTile<PaydayMode>(
                            value: PaydayMode.monthly,
                            title: Text(
                              'Bulanan (Rentang Tanggal Gajian)',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              'Atur kisaran tanggal gajian (misal tgl 20–23). Selama tanggal tersebut tombol "Sudah Gajian" muncul; lewat tanggal akhir otomatis dianggap sudah gajian & sisa uang masuk tabungan.',
                            ),
                          ),
                          if (_mode == PaydayMode.monthly)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<int>(
                                      initialValue: _monthlyRangeStart,
                                      decoration: const InputDecoration(
                                        labelText: 'Dari Tanggal',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: List.generate(31, (i) => i + 1)
                                          .map(
                                            (d) => DropdownMenuItem(
                                              value: d,
                                              child: Text('Tanggal $d'),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() {
                                            _monthlyRangeStart = v;
                                            if (_monthlyRangeEnd < v) {
                                              _monthlyRangeEnd = v;
                                            }
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: DropdownButtonFormField<int>(
                                      initialValue: _monthlyRangeEnd,
                                      decoration: const InputDecoration(
                                        labelText: 'Sampai Tanggal',
                                        border: OutlineInputBorder(),
                                      ),
                                      items: List.generate(31, (i) => i + 1)
                                          .map(
                                            (d) => DropdownMenuItem(
                                              value: d,
                                              child: Text('Tanggal $d'),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _monthlyRangeEnd = v);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Column(
                        children: [
                          const RadioListTile<PaydayMode>(
                            value: PaydayMode.weekly,
                            title: Text(
                              'Mingguan (Pilih Hari Gajian)',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            subtitle: Text(
                              'Setiap hari yang dipilih tiba pada minggu berikutnya, keuangan otomatis diperbarui & sisa dana minggu sebelumnya masuk ke tabungan.',
                            ),
                          ),
                          if (_mode == PaydayMode.weekly)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              child: DropdownButtonFormField<int>(
                                initialValue: _weeklyPayday,
                                decoration: const InputDecoration(
                                  labelText: 'Hari Gajian Mingguan',
                                  border: OutlineInputBorder(),
                                ),
                                items: List.generate(7, (i) => i + 1)
                                    .map(
                                      (d) => DropdownMenuItem(
                                        value: d,
                                        child: Text(
                                          'Setiap Hari ${PaydaySettings.weekdayName(d)}',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _weeklyPayday = v);
                                  }
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: Text(
                          _saving ? 'Menyimpan...' : 'Simpan Siklus Gajian',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
