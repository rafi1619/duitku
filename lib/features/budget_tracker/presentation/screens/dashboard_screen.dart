import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../domain/entities/active_cycle_dashboard.dart';
import '../../domain/entities/payday_settings.dart';
import '../providers/budget_providers.dart';
import '../widgets/account_switcher_sheet.dart';
import '../widgets/expense_input_modal.dart';
import '../widgets/monthly_obligations_section.dart';
import '../widgets/payday_action_banner.dart';
import '../widgets/salary_input_dialog.dart';
import 'cycle_allocation_screen.dart';
import 'makeup_savings_screen.dart';
import 'payday_settings_screen.dart';
import 'profile_screen.dart';
import 'savings_history_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashAsync = ref.watch(dashboardProvider);
    final paydaySettingsAsync = ref.watch(paydaySettingsProvider);
    final isWeeklyIncome = paydaySettingsAsync.when(
      data: (settings) => settings.mode == PaydayMode.weekly,
      loading: () => false,
      error: (_, _) => false,
    );
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icon/app_icon.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DuitKu',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                  ),
                  if (user?.email != null)
                    Text(
                      user!.displayName?.trim().isNotEmpty == true
                          ? '${user.displayName} • ${user.email}'
                          : user.email!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? Colors.grey.shade400
                            : Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Ganti Akun Instan',
            icon: const Icon(Icons.switch_account_rounded),
            onPressed: () => AccountSwitcherSheet.show(context),
          ),
          IconButton(
            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
            onPressed: () => ref.read(themeModeProvider.notifier).toggleTheme(),
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu',
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) async {
              final currentDash = dashAsync.value;
              if (value == 'cycle') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PaydaySettingsScreen(),
                  ),
                );
              } else if (value == 'salary' && currentDash != null) {
                await showSalaryInputDialog(context, currentDash);
              } else if (value == 'allocation') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CycleAllocationScreen(),
                  ),
                );
              } else if (value == 'savings') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SavingsHistoryScreen(),
                  ),
                );
              } else if (value == 'profile') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              } else if (value == 'logout') {
                await FirebaseAuth.instance.signOut();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'cycle',
                child: Row(
                  children: [
                    Icon(Icons.event_repeat_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Siklus Gajian'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'salary',
                child: Row(
                  children: [
                    Icon(Icons.payments_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Input Nominal Gaji'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'allocation',
                child: Row(
                  children: [
                    Icon(Icons.account_tree_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Pos Anggaran'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'savings',
                child: Row(
                  children: [
                    Icon(Icons.savings_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Tabungan'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person_outline_rounded, size: 18),
                    SizedBox(width: 10),
                    Text('Profil'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: Colors.redAccent,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Keluar Akun',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: dashAsync.maybeWhen(
        data: (dash) => FloatingActionButton.extended(
          onPressed: () {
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
                  content: Text('Input nominal gaji terlebih dahulu.'),
                ),
              );
              return;
            }
            ExpenseInputModal.show(context, envelopes: dash.envelopes);
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'Catat Pengeluaran',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        orElse: () => null,
      ),
      body: dashAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Terjadi kesalahan: $err')),
        data: (dash) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ResponsiveLayout.maxDesktopContentWidth,
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  _buildSummaryCard(context, dash),
                  const SizedBox(height: 12),
                  PaydayActionBanner(dashboard: dash),
                  if (dash.monthlyEnvelopes.any(
                    (item) => !item.isArchived,
                  )) ...[
                    const SizedBox(height: 16),
                    MonthlyObligationsSection(
                      obligations: dash.monthlyEnvelopes,
                      savingsBalance: dash.totalSavingsBalance,
                    ),
                  ],
                  const SizedBox(height: 12),
                  _buildSeparatedActionMenus(context, dash),
                  const SizedBox(height: 12),
                  _buildSavingsCard(context, dash),
                  if (isWeeklyIncome) ...[
                    const SizedBox(height: 12),
                    _buildMakeupSavingsCard(context, ref),
                  ],
                  const SizedBox(height: 20),
                  _buildRecentExpensesSection(context, ref, dash),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context, ActiveCycleDashboard dash) {
    return Card(
      elevation: 0,
      color: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dash.cycleLabel,
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sisa Uang Siklus Ini',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              CurrencyFormatter.formatRupiah(dash.totalRemainingCash),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Divider(color: Colors.white12, height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _metricItem('Total Gaji', dash.totalIncome, Colors.white),
                _metricItem(
                  'Terpakai',
                  dash.totalSpent,
                  const Color(0xFFFCA5A5),
                ),
                _metricItem(
                  'Dijatah Pos',
                  dash.totalAllocated,
                  const Color(0xFF93C5FD),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricItem(String label, int amount, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          CurrencyFormatter.formatRupiah(amount),
          style: TextStyle(
            color: valueColor,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  /// Menu terpisah: 1. Siklus Gajian -> 2. Input Nominal Gaji (Popup) -> 3. Pos Anggaran
  Widget _buildSeparatedActionMenus(
    BuildContext context,
    ActiveCycleDashboard dash,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final salaryUnlocked = dash.isCycleConfigured;
    final posUnlocked = dash.isCycleConfigured && dash.hasSalary;

    return Row(
      children: [
        Expanded(
          child: _MenuTileCard(
            icon: Icons.event_repeat_rounded,
            accentColor: const Color(0xFF38BDF8),
            title: 'Siklus Gajian',
            subtitle: dash.isCycleConfigured ? 'Ubah Siklus' : 'Pilih Dulu',
            isLocked: false,
            isDark: isDark,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PaydaySettingsScreen()),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MenuTileCard(
            icon: salaryUnlocked
                ? Icons.payments_rounded
                : Icons.lock_outline_rounded,
            accentColor: const Color(0xFF10B981),
            title: 'Input Gaji',
            subtitle: !salaryUnlocked
                ? 'Pilih Siklus Dulu'
                : (dash.hasSalary ? 'Edit Nominal' : 'Isi Nominal'),
            isLocked: !salaryUnlocked,
            isDark: isDark,
            onTap: () => showSalaryInputDialog(context, dash),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MenuTileCard(
            icon: posUnlocked
                ? Icons.account_tree_rounded
                : Icons.lock_outline_rounded,
            accentColor: const Color(0xFFF59E0B),
            title: 'Pos Anggaran',
            subtitle: !salaryUnlocked
                ? 'Terkunci'
                : (!dash.hasSalary
                      ? 'Input Gaji Dulu'
                      : '${dash.envelopes.length} Pos'),
            isLocked: !posUnlocked,
            isDark: isDark,
            onTap: () {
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
                      'Input nominal gaji dulu lewat menu Input Gaji.',
                    ),
                  ),
                );
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const CycleAllocationScreen(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSavingsCard(BuildContext context, ActiveCycleDashboard dash) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: const Color(0xFF10B981).withValues(alpha: 0.35),
        ),
      ),
      color: isDark
          ? const Color(0xFF10B981).withValues(alpha: 0.12)
          : const Color(0xFFECFDF5),
      child: ListTile(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const SavingsHistoryScreen())),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFF10B981),
          child: Icon(Icons.savings_rounded, color: Colors.white),
        ),
        title: const Text(
          'Tabungan Sisa Gaji',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          CurrencyFormatter.formatRupiah(dash.totalSavingsBalance),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }

  Widget _buildMakeupSavingsCard(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(makeupSavingsProvider);
    return Card(
      child: ListTile(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const MakeupSavingsScreen())),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFF472B6),
          child: Icon(
            Icons.face_retouching_natural_rounded,
            color: Colors.white,
          ),
        ),
        title: const Text(
          'Tabungan Makeup',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: summaryAsync.when(
          loading: () => const Text('Memuat saldo...'),
          error: (_, _) =>
              const Text('Sisihkan uang jajan mingguan untuk Makeup'),
          data: (summary) => Text(
            '${CurrencyFormatter.formatRupiah(summary.balance)} • '
            'Disisihkan ${CurrencyFormatter.formatRupiah(summary.weeklyContributionAmount)}/minggu',
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }

  Widget _buildRecentExpensesSection(
    BuildContext context,
    WidgetRef ref,
    ActiveCycleDashboard dash,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Riwayat Pengeluaran Siklus Ini',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (dash.recentExpenses.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Belum ada pengeluaran tercatat di siklus ini.',
                  style: TextStyle(
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          )
        else
          ...dash.recentExpenses.map((item) {
            final color = CategoryVisualHelper.parseHexColor(
              item.categoryColorHex,
            );
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: color.withValues(alpha: 0.14),
                  child: Icon(
                    CategoryVisualHelper.getIcon(item.categoryIconName),
                    color: color,
                    size: 18,
                  ),
                ),
                title: Text(
                  item.note?.isNotEmpty == true
                      ? '${item.categoryName} • ${item.note}'
                      : item.categoryName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(item.spentDate),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '- ${CurrencyFormatter.formatRupiah(item.amount)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      tooltip: 'Hapus Transaksi',
                      onPressed: () async {
                        await ref
                            .read(budgetRepositoryProvider)
                            .deleteExpense(item.id);
                        refreshAllBudgetProviders(ref);
                      },
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _MenuTileCard extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final bool isLocked;
  final bool isDark;
  final VoidCallback onTap;

  const _MenuTileCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.isLocked,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = isLocked ? Colors.grey : accentColor;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: effectiveColor.withValues(alpha: isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: effectiveColor),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: isLocked ? Colors.grey : null,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: isLocked
                      ? Colors.grey
                      : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
