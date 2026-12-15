import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/firebase_budget_repository.dart';
import '../../data/services/account_switcher_service.dart';
import '../../domain/entities/active_cycle_dashboard.dart';
import '../../domain/entities/makeup_savings_item.dart';
import '../../domain/entities/makeup_savings_summary.dart';
import '../../domain/entities/payday_settings.dart';
import '../../domain/entities/savings_entry.dart';
import '../../domain/repositories/budget_repository.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.dark;

  void toggleTheme() {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// Jam & Kalender Device Real-Time (hanya untuk tampilan jam & cek pergantian hari)
class DeviceClockNotifier extends Notifier<DateTime>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  DateTime build() {
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      state = DateTime.now();
    });
    ref.onDispose(() {
      _timer?.cancel();
      WidgetsBinding.instance.removeObserver(this);
    });
    return DateTime.now();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      super.state = DateTime.now();
    }
  }

  void syncNow() {
    state = DateTime.now();
  }
}

final deviceClockProvider = NotifierProvider<DeviceClockNotifier, DateTime>(
  DeviceClockNotifier.new,
);

final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.userChanges();
});

final accountSwitcherServiceProvider = Provider<AccountSwitcherService>((ref) {
  return AccountSwitcherService();
});

class SavedAccountsNotifier extends AsyncNotifier<List<SavedAccount>> {
  @override
  Future<List<SavedAccount>> build() async {
    return ref.read(accountSwitcherServiceProvider).loadAccounts();
  }

  Future<void> saveAccount(SavedAccount account) async {
    await ref.read(accountSwitcherServiceProvider).saveOrUpdateAccount(account);
    ref.invalidateSelf();
  }

  Future<void> updateMeta({
    required String uid,
    String? label,
    String? cycleHint,
  }) async {
    await ref
        .read(accountSwitcherServiceProvider)
        .updateAccountMeta(uid: uid, label: label, cycleHint: cycleHint);
    ref.invalidateSelf();
  }

  Future<void> updateCredentials({
    required String uid,
    String? email,
    String? password,
  }) async {
    await ref
        .read(accountSwitcherServiceProvider)
        .updateAccountCredentials(uid: uid, email: email, password: password);
    ref.invalidateSelf();
  }

  Future<void> removeAccount(String uid) async {
    await ref.read(accountSwitcherServiceProvider).removeAccount(uid);
    ref.invalidateSelf();
  }

  Future<void> switchToAccount(SavedAccount account) async {
    await ref.read(accountSwitcherServiceProvider).switchToAccount(account);
  }
}

final savedAccountsProvider =
    AsyncNotifierProvider<SavedAccountsNotifier, List<SavedAccount>>(
      SavedAccountsNotifier.new,
    );

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  final user =
      ref.watch(authStateProvider).value ?? FirebaseAuth.instance.currentUser;
  if (user == null) {
    throw StateError('Pengguna belum login.');
  }
  return FirebaseBudgetRepository(
    database: FirebaseDatabase.instance,
    uid: user.uid,
  );
});

/// Tidak lagi di-reset tiap 15 detik oleh deviceClockProvider sehingga layar bebas kedip
final dashboardProvider = StreamProvider<ActiveCycleDashboard>((ref) {
  final repo = ref.watch(budgetRepositoryProvider);
  return repo.watchActiveCycleDashboard(DateTime.now());
});

final paydaySettingsProvider = FutureProvider<PaydaySettings>((ref) async {
  final repo = ref.watch(budgetRepositoryProvider);
  return repo.getPaydaySettings();
});

final savingsHistoryProvider = FutureProvider<List<SavingsEntry>>((ref) async {
  final repo = ref.watch(budgetRepositoryProvider);
  return repo.getSavingsHistory();
});

final makeupSavingsProvider = FutureProvider<MakeupSavingsSummary>((ref) async {
  ref.watch(dashboardProvider);
  final repo = ref.watch(budgetRepositoryProvider);
  return repo.getMakeupSavingsSummary();
});

final makeupItemsProvider = FutureProvider<List<MakeupSavingsItem>>((
  ref,
) async {
  final repo = ref.watch(budgetRepositoryProvider);
  return repo.getMakeupItems();
});

void refreshAllBudgetProviders(WidgetRef ref) {
  ref.read(deviceClockProvider.notifier).syncNow();
  ref.invalidate(dashboardProvider);
  ref.invalidate(paydaySettingsProvider);
  ref.invalidate(savingsHistoryProvider);
  ref.invalidate(makeupSavingsProvider);
  ref.invalidate(makeupItemsProvider);
}
