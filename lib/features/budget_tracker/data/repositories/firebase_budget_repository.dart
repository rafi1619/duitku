import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/active_cycle_dashboard.dart';
import '../../domain/entities/category_envelope.dart';
import '../../domain/entities/makeup_savings_item.dart';
import '../../domain/entities/makeup_savings_summary.dart';
import '../../domain/entities/payday_settings.dart';
import '../../domain/entities/savings_entry.dart';
import '../../domain/repositories/budget_repository.dart';

class _DevicePeriodInfo {
  final String periodKey;
  final String cycleLabel;
  final String startDate;
  final String rangeLabel;
  final bool isInMonthlyWindow;
  final bool isAfterMonthlyWindow;

  const _DevicePeriodInfo({
    required this.periodKey,
    required this.cycleLabel,
    required this.startDate,
    required this.rangeLabel,
    this.isInMonthlyWindow = false,
    this.isAfterMonthlyWindow = false,
  });
}

class FirebaseBudgetRepository implements BudgetRepository {
  final FirebaseDatabase database;
  final String uid;

  FirebaseBudgetRepository({required this.database, required this.uid});

  DatabaseReference get _userRef => database.ref('users/$uid');
  DatabaseReference get _settingsRef => _userRef.child('settings');
  DatabaseReference get _cyclesRef => _userRef.child('cycles');
  DatabaseReference get _categoriesRef => _userRef.child('categories');
  DatabaseReference get _expensesRef => _userRef.child('expenses');
  DatabaseReference get _savingsRef => _userRef.child('savings_ledger');
  DatabaseReference get _makeupLedgerRef => _userRef.child('makeup_ledger');
  DatabaseReference get _makeupItemsRef => _userRef.child('makeup_items');

  int _nextNumericId() => DateTime.now().microsecondsSinceEpoch;

  int _effectiveDayOfMonth(int year, int month, int desiredDay) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return desiredDay.clamp(1, lastDay).toInt();
  }

  String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  Future<int> _weeklyMakeupContributionForCycle(int cycleId) async {
    final snapshot = await _makeupLedgerRef.child('weekly_$cycleId').get();
    final entry = _asMap(snapshot.value);
    return entry['type'] == 'weekly_contribution' ? _asInt(entry['amount']) : 0;
  }

  Future<int> _ensureWeeklyMakeupContribution({
    required int cycleId,
    required int salaryAmount,
  }) async {
    final paydaySettings = await getPaydaySettings();
    if (paydaySettings.mode != PaydayMode.weekly || salaryAmount <= 0) return 0;

    final settingSnapshot = await _settingsRef
        .child('makeupWeeklyContribution')
        .get();
    final configuredAmount = _asInt(settingSnapshot.value);
    if (configuredAmount <= 0) return 0;

    final entryRef = _makeupLedgerRef.child('weekly_$cycleId');
    final existingSnapshot = await entryRef.get();
    if (existingSnapshot.exists) {
      return _asInt(_asMap(existingSnapshot.value)['amount']);
    }

    final cycleSnapshot = await _cyclesRef.child('$cycleId').get();
    final cycle = _asMap(cycleSnapshot.value);
    final allocations = _asMap(cycle['allocations']);
    final monthlyIds = await _monthlyCategoryIds();
    final dailyAllocated = _sumDailyAllocations(allocations, monthlyIds);
    final monthlySpent = await _sumMonthlyExpensesForCycle(cycleId, monthlyIds);
    final availableAfterDailyBudgets =
        (salaryAmount - dailyAllocated - monthlySpent)
            .clamp(0, salaryAmount)
            .toInt();
    final contribution = configuredAmount < availableAfterDailyBudgets
        ? configuredAmount
        : availableAfterDailyBudgets;
    if (contribution <= 0) return 0;

    DateTime contributionDate = DateTime.now();
    final startDate = cycle['startDate']?.toString();
    if (startDate != null) {
      contributionDate = DateTime.tryParse(startDate) ?? contributionDate;
    }
    final now = DateTime.now();
    await entryRef.set({
      'type': 'weekly_contribution',
      'amount': contribution,
      'cycleId': cycleId,
      'periodKey': _monthKey(contributionDate),
      'note': 'Sisihan tabungan Makeup mingguan',
      'createdAt': now.toIso8601String(),
    });
    return contribution;
  }

  _DevicePeriodInfo _resolvePeriodFromDevice(
    PaydaySettings settings,
    DateTime now,
  ) {
    final today = DateTime(now.year, now.month, now.day);

    if (settings.mode == PaydayMode.weekly) {
      final targetWeekday = settings.weeklyPayday.clamp(1, 7);
      final diff = (today.weekday - targetWeekday + 7) % 7;
      final weekStart = today.subtract(Duration(days: diff));
      final weekEnd = weekStart.add(const Duration(days: 6));
      final startStr = _formatDate(weekStart);

      return _DevicePeriodInfo(
        periodKey: 'W_$startStr',
        cycleLabel:
            'Mingguan (${weekStart.day} ${_shortMonth(weekStart.month)} - ${weekEnd.day} ${_shortMonth(weekEnd.month)} ${weekEnd.year})',
        startDate: startStr,
        rangeLabel:
            'Mingguan • Setiap ${PaydaySettings.weekdayName(targetWeekday)}',
      );
    }

    // Mode Bulanan dengan rentang tanggal gajian (misal tgl 20 - 23)
    final rStart = settings.monthlyRangeStart.clamp(1, 31);
    final rEnd = settings.monthlyRangeEnd.clamp(rStart, 31);
    final effStart = _effectiveDayOfMonth(today.year, today.month, rStart);
    final effEnd = _effectiveDayOfMonth(today.year, today.month, rEnd);

    final mStr = today.month.toString().padLeft(2, '0');
    final currentMonthKey = 'M_${today.year}-$mStr';

    final prevDate = DateTime(today.year, today.month - 1, 1);
    final prevMStr = prevDate.month.toString().padLeft(2, '0');
    final prevMonthKey = 'M_${prevDate.year}-$prevMStr';

    final isInWindow = today.day >= effStart && today.day <= effEnd;
    final isAfterWindow = today.day > effEnd;

    // Jika belum masuk rentang tanggal gajian bulan ini, siklus aktif adalah siklus bulan lalu
    // yang menunggu rentang tanggal gajian bulan ini.
    final activeKey = today.day < effStart ? prevMonthKey : currentMonthKey;
    final activeMonthName = today.day < effStart
        ? '${_fullMonth(prevDate.month)} ${prevDate.year}'
        : '${_fullMonth(today.month)} ${today.year}';
    final startStr = today.day < effStart
        ? '${prevDate.year}-$prevMStr-${_effectiveDayOfMonth(prevDate.year, prevDate.month, rStart).toString().padLeft(2, '0')}'
        : '${today.year}-$mStr-${effStart.toString().padLeft(2, '0')}';

    return _DevicePeriodInfo(
      periodKey: activeKey,
      cycleLabel: 'Bulanan ($activeMonthName • Tgl $rStart-$rEnd)',
      startDate: startStr,
      rangeLabel: 'Bulanan • Tgl $rStart - $rEnd',
      isInMonthlyWindow: isInWindow,
      isAfterMonthlyWindow: isAfterWindow,
    );
  }

  Map<String, dynamic> _asMap(Object? value) {
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    return {};
  }

  int _asInt(Object? v, [int fallback = 0]) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  Future<Set<String>> _monthlyCategoryIds() async {
    final snapshot = await _categoriesRef.get();
    final categories = _asMap(snapshot.value);
    return categories.entries
        .where((entry) => _asMap(entry.value)['budgetType'] == 'monthly')
        .map((entry) => entry.key)
        .toSet();
  }

  int _sumDailyAllocations(
    Map<String, dynamic> allocations,
    Set<String> monthlyCategoryIds,
  ) {
    return allocations.entries
        .where((entry) => !monthlyCategoryIds.contains(entry.key))
        .fold<int>(0, (sum, entry) => sum + _asInt(entry.value));
  }

  String _monthPeriodKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  Future<int> _sumMonthlyExpensesForCycle(
    int cycleId,
    Set<String> monthlyCategoryIds,
  ) async {
    if (monthlyCategoryIds.isEmpty) return 0;
    final snapshot = await _expensesRef.get();
    final expenses = _asMap(snapshot.value);
    var total = 0;
    for (final value in expenses.values) {
      final expense = _asMap(value);
      if (_asInt(expense['cycleId']) == cycleId &&
          monthlyCategoryIds.contains('${_asInt(expense['categoryId'])}')) {
        total += _asInt(expense['amount']);
      }
    }
    return total;
  }

  Future<void> _migrateMonthlyObligationSchema(DateTime now) async {
    final versionSnap = await _settingsRef
        .child('monthlyObligationSchemaVersion')
        .get();
    if (_asInt(versionSnap.value) >= 1) return;

    final categoriesSnap = await _categoriesRef.get();
    final categories = _asMap(categoriesSnap.value);
    final monthlyIds = categories.entries
        .where((entry) => _asMap(entry.value)['budgetType'] == 'monthly')
        .map((entry) => entry.key)
        .toSet();

    final updates = <String, Object?>{
      'settings/monthlyObligationSchemaVersion': 1,
    };
    if (monthlyIds.isEmpty) {
      await _userRef.update(updates);
      return;
    }

    final settings = await getPaydaySettings();
    final cycleSnap = await _cyclesRef.get();
    final cycles = _asMap(cycleSnap.value);
    Map<String, dynamic>? activeCycle;
    for (final value in cycles.values) {
      final cycle = _asMap(value);
      if (cycle['status'] == 'active') {
        activeCycle = cycle;
        break;
      }
    }
    final resolvedActiveCycle =
        activeCycle ?? await _getOrCreateActiveCycleMap(now, settings);

    final cycleId = _asInt(resolvedActiveCycle['id']);
    final allocations = _asMap(resolvedActiveCycle['allocations']);
    for (final categoryId in monthlyIds) {
      final category = _asMap(categories[categoryId]);
      final legacyAmount = _asInt(allocations[categoryId]);
      if (category['monthlyAmount'] == null && legacyAmount > 0) {
        updates['categories/$categoryId/monthlyAmount'] = legacyAmount;
      }
      if (allocations.containsKey(categoryId)) {
        updates['cycles/$cycleId/allocations/$categoryId'] = null;
      }
    }

    final dailyAllocated = _sumDailyAllocations(allocations, monthlyIds);
    final monthlySpent = await _sumMonthlyExpensesForCycle(cycleId, monthlyIds);
    final makeupContribution = await _weeklyMakeupContributionForCycle(cycleId);
    final totalIncome =
        _asInt(resolvedActiveCycle['salaryAmount']) +
        _asInt(resolvedActiveCycle['extraIncomeAmount']);
    final autoSaveAmount =
        (totalIncome - dailyAllocated - monthlySpent - makeupContribution)
            .clamp(0, totalIncome)
            .toInt();
    final autoSaveKey = 'auto_unalloc_$cycleId';
    updates['savings_ledger/$autoSaveKey'] = autoSaveAmount > 0
        ? {
            'id': cycleId,
            'sourceCycleId': cycleId,
            'type': 'unallocated_auto_save',
            'amount': autoSaveAmount,
            'note':
                'Sisa gaji belum dijatah (${resolvedActiveCycle['cycleLabel'] ?? ''})',
            'createdAt': now.toIso8601String(),
          }
        : null;

    await _userRef.update(updates);
  }

  @override
  Future<PaydaySettings> getPaydaySettings() async {
    final snap = await _settingsRef.get();
    final data = _asMap(snap.value);
    if (data.isEmpty) {
      return const PaydaySettings(
        isConfigured: false,
        mode: PaydayMode.monthly,
        monthlyRangeStart: 20,
        monthlyRangeEnd: 23,
        weeklyPayday: 5,
      );
    }
    final modeStr = data['mode']?.toString() ?? 'monthly';
    final start = _asInt(data['monthlyRangeStart'], 20).clamp(1, 31);
    final end = _asInt(data['monthlyRangeEnd'], 23).clamp(start, 31);
    return PaydaySettings(
      isConfigured: data['isConfigured'] == true,
      mode: modeStr == 'weekly' ? PaydayMode.weekly : PaydayMode.monthly,
      monthlyRangeStart: start,
      monthlyRangeEnd: end,
      weeklyPayday: _asInt(data['weeklyPayday'], 5).clamp(1, 7),
    );
  }

  @override
  Future<void> updatePaydaySettings(PaydaySettings settings) async {
    final rStart = settings.monthlyRangeStart.clamp(1, 31);
    final rEnd = settings.monthlyRangeEnd.clamp(rStart, 31);
    final normalized = PaydaySettings(
      isConfigured: true,
      mode: settings.mode,
      monthlyRangeStart: rStart,
      monthlyRangeEnd: rEnd,
      weeklyPayday: settings.weeklyPayday.clamp(1, 7),
    );

    final now = DateTime.now();
    final targetPeriod = _resolvePeriodFromDevice(normalized, now);
    final activeCycle = await _getOrCreateActiveCycleMap(now, normalized);
    final cycleId = _asInt(activeCycle['id']);

    // Simpan setting dan metadata siklus secara atomik agar listener dashboard
    // tidak sempat membaca setting baru bersama periodKey siklus yang lama,
    // yang bisa dianggap sebagai payday rollover.
    await _userRef.update({
      'settings/isConfigured': true,
      'settings/mode': normalized.mode == PaydayMode.weekly
          ? 'weekly'
          : 'monthly',
      'settings/monthlyRangeStart': normalized.monthlyRangeStart,
      'settings/monthlyRangeEnd': normalized.monthlyRangeEnd,
      'settings/weeklyPayday': normalized.weeklyPayday,
      'settings/updatedAt': now.toIso8601String(),
      'cycles/$cycleId/periodKey': targetPeriod.periodKey,
      'cycles/$cycleId/cycleLabel': targetPeriod.cycleLabel,
      'cycles/$cycleId/startDate': targetPeriod.startDate,
    });

    if (normalized.mode == PaydayMode.weekly) {
      final salaryAmount = _asInt(activeCycle['salaryAmount']);
      await _ensureWeeklyMakeupContribution(
        cycleId: cycleId,
        salaryAmount: salaryAmount,
      );
      await _syncUnallocatedToSavings(
        cycleId: cycleId,
        cycleLabel: targetPeriod.cycleLabel,
        totalIncome: salaryAmount + _asInt(activeCycle['extraIncomeAmount']),
        totalAllocated: _sumDailyAllocations(
          _asMap(activeCycle['allocations']),
          await _monthlyCategoryIds(),
        ),
      );
    }
  }

  Future<Map<String, dynamic>> _getOrCreateActiveCycleMap(
    DateTime now, [
    PaydaySettings? cachedSettings,
  ]) async {
    final settings = cachedSettings ?? await getPaydaySettings();
    final targetPeriod = _resolvePeriodFromDevice(settings, now);

    final snap = await _cyclesRef.get();
    final allCycles = _asMap(snap.value);

    Map<String, dynamic>? activeCycle;
    for (final entry in allCycles.entries) {
      final item = _asMap(entry.value);
      if (item['status'] == 'active') {
        activeCycle = item;
        break;
      }
    }

    if (activeCycle == null) {
      final newId = _nextNumericId();
      final created = <String, dynamic>{
        'id': newId,
        'periodKey': targetPeriod.periodKey,
        'cycleLabel': targetPeriod.cycleLabel,
        'startDate': targetPeriod.startDate,
        'salaryAmount': 0,
        'extraIncomeAmount': 0,
        'status': 'active',
        'allocations': <String, dynamic>{},
        'createdAt': now.toIso8601String(),
      };
      await _cyclesRef.child('$newId').set(created);
      return created;
    }

    return activeCycle;
  }

  @override
  Future<PaydayRolloverResult?> syncCycleWithDeviceTime(DateTime now) async {
    final settings = await getPaydaySettings();
    final activeCycle = await _getOrCreateActiveCycleMap(now, settings);
    if (!settings.isConfigured) return null;

    final targetPeriod = _resolvePeriodFromDevice(settings, now);
    final currentKey = activeCycle['periodKey']?.toString() ?? '';
    final cycleId = _asInt(activeCycle['id']);

    // Mode Mingguan: otomatis rollover begitu hari gajian minggu berikutnya tiba
    if (settings.mode == PaydayMode.weekly) {
      if (currentKey == targetPeriod.periodKey) {
        if (activeCycle['cycleLabel'] != targetPeriod.cycleLabel) {
          await _cyclesRef.child('$cycleId').update({
            'cycleLabel': targetPeriod.cycleLabel,
          });
        }
        return null;
      }

      final prevSalary = _asInt(activeCycle['salaryAmount']);
      if (prevSalary <= 0) {
        await _cyclesRef.child('$cycleId').update({
          'periodKey': targetPeriod.periodKey,
          'cycleLabel': targetPeriod.cycleLabel,
          'startDate': targetPeriod.startDate,
        });
        return null;
      }

      return confirmPaydayAndStartNewCycle(
        newSalaryAmount: prevSalary,
        receivedDate: _formatDate(now),
        copyPreviousAllocations: true,
        customCycleLabel: targetPeriod.cycleLabel,
      );
    }

    // Mode Bulanan:
    // 1. Jika sedang di dalam rentang tanggal (mis. 20-23) & belum dikonfirmasi -> biarkan tombol "Sudah Gajian" tampil
    if (targetPeriod.isInMonthlyWindow &&
        currentKey != targetPeriod.periodKey) {
      return null;
    }

    // 2. Jika sudah lewat tanggal akhir rentang (mis. lewat tgl 23) & belum dikonfirmasi -> auto-rollover!
    if (targetPeriod.isAfterMonthlyWindow &&
        currentKey != targetPeriod.periodKey) {
      final prevSalary = _asInt(activeCycle['salaryAmount']);
      if (prevSalary <= 0) {
        await _cyclesRef.child('$cycleId').update({
          'periodKey': targetPeriod.periodKey,
          'cycleLabel': targetPeriod.cycleLabel,
          'startDate': targetPeriod.startDate,
        });
        return null;
      }

      return confirmPaydayAndStartNewCycle(
        newSalaryAmount: prevSalary,
        receivedDate: _formatDate(now),
        copyPreviousAllocations: true,
        customCycleLabel: targetPeriod.cycleLabel,
      );
    }

    if (activeCycle['cycleLabel'] != targetPeriod.cycleLabel) {
      await _cyclesRef.child('$cycleId').update({
        'cycleLabel': targetPeriod.cycleLabel,
      });
    }
    return null;
  }

  @override
  Stream<ActiveCycleDashboard> watchActiveCycleDashboard(DateTime now) {
    return _userRef.onValue.asyncMap((_) {
      return getActiveCycleDashboard(now: now);
    });
  }

  @override
  Future<ActiveCycleDashboard> getActiveCycleDashboard({DateTime? now}) async {
    final effectiveNow = now ?? DateTime.now();
    await _migrateMonthlyObligationSchema(effectiveNow);
    await syncCycleWithDeviceTime(effectiveNow);

    final settings = await getPaydaySettings();
    final periodInfo = _resolvePeriodFromDevice(settings, effectiveNow);
    final activeCycle = await _getOrCreateActiveCycleMap(
      effectiveNow,
      settings,
    );
    final cycleId = _asInt(activeCycle['id']);
    final currentKey =
        activeCycle['periodKey']?.toString() ?? periodInfo.periodKey;
    final salaryAmount = _asInt(activeCycle['salaryAmount']);
    final extraIncomeAmount = _asInt(activeCycle['extraIncomeAmount']);
    final allocationsMap = _asMap(activeCycle['allocations']);

    // Baca kategori
    final catSnap = await _categoriesRef.get();
    final rawCats = _asMap(catSnap.value);
    final categoriesList = rawCats.values.map((v) => _asMap(v)).toList()
      ..sort(
        (a, b) => _asInt(a['sortOrder']).compareTo(_asInt(b['sortOrder'])),
      );

    // Baca pengeluaran siklus aktif
    final expSnap = await _expensesRef.get();
    final rawExps = _asMap(expSnap.value);
    final spentByCat = <int, int>{};
    final cycleExpenseMaps = <Map<String, dynamic>>[];

    for (final v in rawExps.values) {
      final item = _asMap(v);
      if (_asInt(item['cycleId']) == cycleId) {
        final catId = _asInt(item['categoryId']);
        final amt = _asInt(item['amount']);
        spentByCat[catId] = (spentByCat[catId] ?? 0) + amt;
        cycleExpenseMaps.add(item);
      }
    }

    cycleExpenseMaps.sort((a, b) => _asInt(b['id']).compareTo(_asInt(a['id'])));

    final savingsSnap = await _savingsRef.get();
    final rawSavings = _asMap(savingsSnap.value);
    final currentMonthKey =
        '${effectiveNow.year}-${effectiveNow.month.toString().padLeft(2, '0')}';
    final paidPeriodByCategory = <int, String>{};
    for (final value in rawSavings.values) {
      final entry = _asMap(value);
      if (entry['type'] != 'scheduled_monthly_payment') continue;
      final categoryId = _asInt(entry['categoryId']);
      final periodKey = entry['periodKey']?.toString() ?? '';
      if (periodKey.isNotEmpty &&
          periodKey.compareTo(paidPeriodByCategory[categoryId] ?? '') > 0) {
        paidPeriodByCategory[categoryId] = periodKey;
      }
    }

    final envelopes = <CategoryEnvelope>[];
    final catById = <int, Map<String, dynamic>>{};
    var totalAllocated = 0;
    var totalSpent = 0;

    for (final cat in categoriesList) {
      final catId = _asInt(cat['id']);
      catById[catId] = cat;
      final archived =
          cat['isArchived'] == true || _asInt(cat['isArchived']) == 1;
      final isMonthly = cat['budgetType'] == 'monthly';
      final monthlyAmount = isMonthly
          ? _asInt(cat['monthlyAmount'], _asInt(allocationsMap['$catId']))
          : 0;
      final allocated = isMonthly ? 0 : _asInt(allocationsMap['$catId']);
      final spent = spentByCat[catId] ?? 0;
      final rawDueDay = cat['dueDay'];
      final dueDay = rawDueDay == null
          ? null
          : _asInt(rawDueDay).clamp(1, 31).toInt();
      final effectiveDueDay = dueDay == null
          ? null
          : _effectiveDayOfMonth(effectiveNow.year, effectiveNow.month, dueDay);
      final paidPeriodKey = paidPeriodByCategory[catId];
      final isPaidThisMonth = paidPeriodKey == currentMonthKey;

      if (archived && allocated == 0 && spent == 0 && monthlyAmount == 0) {
        continue;
      }

      if (!isMonthly) totalAllocated += allocated;
      totalSpent += spent;

      envelopes.add(
        CategoryEnvelope(
          categoryId: catId,
          categoryName: cat['name']?.toString() ?? 'Pos',
          budgetType: isMonthly
              ? CategoryBudgetType.monthly
              : CategoryBudgetType.daily,
          iconName: cat['iconName']?.toString() ?? 'category',
          colorHex: cat['colorHex']?.toString() ?? '#10B981',
          sortOrder: _asInt(cat['sortOrder']),
          isArchived: archived,
          allocatedAmount: allocated,
          monthlyAmount: monthlyAmount,
          dueDay: dueDay,
          isDue: effectiveDueDay != null && effectiveNow.day >= effectiveDueDay,
          isPaidThisMonth: isPaidThisMonth,
          paidPeriodKey: paidPeriodKey,
          spentAmount: spent,
        ),
      );
    }

    final recentExpenses = cycleExpenseMaps.map((e) {
      final catId = _asInt(e['categoryId']);
      final cat = catById[catId];
      return ExpenseItem(
        id: _asInt(e['id']),
        categoryId: catId,
        categoryName: cat?['name']?.toString() ?? 'Pos Anggaran',
        categoryColorHex: cat?['colorHex']?.toString() ?? '#10B981',
        categoryIconName: cat?['iconName']?.toString() ?? 'category',
        amount: _asInt(e['amount']),
        note: e['note']?.toString(),
        spentDate: e['spentDate']?.toString() ?? _formatDate(effectiveNow),
      );
    }).toList();

    // Hitung saldo tabungan
    var totalSavingsBalance = 0;
    var autoSavedCurrentCycle = 0;

    for (final v in rawSavings.values) {
      final item = _asMap(v);
      final amt = _asInt(item['amount']);
      final type = item['type']?.toString() ?? '';
      if (type == 'manual_withdraw' || type == 'scheduled_monthly_payment') {
        totalSavingsBalance -= amt;
      } else {
        totalSavingsBalance += amt;
      }
      if (type == 'unallocated_auto_save' &&
          _asInt(item['sourceCycleId']) == cycleId) {
        autoSavedCurrentCycle = amt;
      }
    }
    final weeklyMakeupContribution = await _weeklyMakeupContributionForCycle(
      cycleId,
    );

    // Tombol "Sudah Gajian" tampil saat siklus sudah dikonfigurasi, mode bulanan,
    // tanggal saat ini di dalam rentang (mis. 20-23), dan siklus bulan ini belum dikonfirmasi.
    final showPaydayBtn =
        settings.isConfigured &&
        settings.mode == PaydayMode.monthly &&
        periodInfo.isInMonthlyWindow &&
        currentKey != periodInfo.periodKey;

    return ActiveCycleDashboard(
      cycleId: cycleId,
      periodKey: currentKey,
      cycleLabel:
          activeCycle['cycleLabel']?.toString() ?? periodInfo.cycleLabel,
      startDate: activeCycle['startDate']?.toString() ?? periodInfo.startDate,
      salaryAmount: salaryAmount,
      extraIncomeAmount: extraIncomeAmount,
      totalAllocated: totalAllocated,
      totalSpent: totalSpent,
      autoSavedFromUnallocated: autoSavedCurrentCycle,
      totalSavingsBalance: totalSavingsBalance,
      weeklyMakeupContributionAmount: weeklyMakeupContribution,
      isCycleConfigured: settings.isConfigured,
      paydayBanner: PaydayBannerState(
        showPaydayButton: showPaydayBtn,
        mode: settings.mode,
        configuredRangeLabel: settings.isConfigured
            ? periodInfo.rangeLabel
            : 'Belum dipilih — atur siklus dulu',
        isOverdue: false,
      ),
      envelopes: envelopes,
      recentExpenses: recentExpenses,
    );
  }

  Future<void> _syncUnallocatedToSavings({
    required int cycleId,
    required String cycleLabel,
    required int totalIncome,
    required int totalAllocated,
  }) async {
    final monthlyIds = await _monthlyCategoryIds();
    final monthlySpent = await _sumMonthlyExpensesForCycle(cycleId, monthlyIds);
    final makeupContribution = await _weeklyMakeupContributionForCycle(cycleId);
    final unallocated =
        totalIncome - totalAllocated - monthlySpent - makeupContribution;
    final autoSaveAmount = unallocated > 0 ? unallocated : 0;
    final entryKey = 'auto_unalloc_$cycleId';

    if (autoSaveAmount > 0) {
      await _savingsRef.child(entryKey).set({
        'id': cycleId,
        'sourceCycleId': cycleId,
        'type': 'unallocated_auto_save',
        'amount': autoSaveAmount,
        'note': 'Sisa gaji belum dijatah ($cycleLabel)',
        'createdAt': DateTime.now().toIso8601String(),
      });
    } else {
      await _savingsRef.child(entryKey).remove();
    }
  }

  @override
  Future<void> updateCycleSalary({
    required int cycleId,
    required int salaryAmount,
    int extraIncomeAmount = 0,
  }) async {
    if (salaryAmount <= 0) {
      throw ArgumentError('Nominal gaji harus lebih dari Rp 0.');
    }
    if (extraIncomeAmount < 0) {
      throw ArgumentError('Pemasukan tambahan tidak boleh negatif.');
    }

    final settings = await getPaydaySettings();
    if (!settings.isConfigured) {
      throw StateError('Pilih siklus gajian terlebih dahulu.');
    }

    final cycleSnap = await _cyclesRef.child('$cycleId').get();
    final cycleData = _asMap(cycleSnap.value);
    final allocMap = _asMap(cycleData['allocations']);
    final totalAllocated = _sumDailyAllocations(
      allocMap,
      await _monthlyCategoryIds(),
    );

    await _cyclesRef.child('$cycleId').update({
      'salaryAmount': salaryAmount,
      'extraIncomeAmount': extraIncomeAmount,
    });

    await _ensureWeeklyMakeupContribution(
      cycleId: cycleId,
      salaryAmount: salaryAmount,
    );

    await _syncUnallocatedToSavings(
      cycleId: cycleId,
      cycleLabel: cycleData['cycleLabel']?.toString() ?? '',
      totalIncome: salaryAmount + extraIncomeAmount,
      totalAllocated: totalAllocated,
    );
  }

  @override
  Future<int> createCategory({
    required String name,
    required CategoryBudgetType budgetType,
    required String iconName,
    required String colorHex,
    required int amount,
    int? dueDay,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Nama pos anggaran tidak boleh kosong.');
    }
    if (amount <= 0) {
      throw ArgumentError('Nominal pos harus lebih dari Rp 0.');
    }
    if (budgetType == CategoryBudgetType.monthly &&
        (dueDay == null || dueDay < 1 || dueDay > 31)) {
      throw ArgumentError('Tanggal jatuh tempo harus antara 1 sampai 31.');
    }

    final now = DateTime.now();
    final settings = await getPaydaySettings();
    if (!settings.isConfigured) {
      throw StateError('Pilih siklus gajian terlebih dahulu.');
    }

    final activeCycle = await _getOrCreateActiveCycleMap(now, settings);
    final salary = _asInt(activeCycle['salaryAmount']);
    if (salary <= 0) {
      throw StateError(
        'Masukkan nominal gaji terlebih dahulu sebelum membuat pos anggaran.',
      );
    }

    final catId = _nextNumericId();
    final cycleId = _asInt(activeCycle['id']);

    final isMonthly = budgetType == CategoryBudgetType.monthly;
    await _categoriesRef.child('$catId').set({
      'id': catId,
      'name': trimmed,
      'budgetType': isMonthly ? 'monthly' : 'daily',
      'iconName': iconName,
      'colorHex': colorHex,
      if (isMonthly) 'monthlyAmount': amount,
      if (isMonthly) 'dueDay': dueDay,
      'sortOrder': catId,
      'isArchived': false,
      'updatedAt': now.toIso8601String(),
    });

    if (!isMonthly) {
      await _cyclesRef.child('$cycleId/allocations/$catId').set(amount);
    }

    final updatedCycleSnap = await _cyclesRef.child('$cycleId').get();
    final updatedCycle = _asMap(updatedCycleSnap.value);
    final allocMap = _asMap(updatedCycle['allocations']);
    final totalAlloc = _sumDailyAllocations(
      allocMap,
      await _monthlyCategoryIds(),
    );

    await _syncUnallocatedToSavings(
      cycleId: cycleId,
      cycleLabel: updatedCycle['cycleLabel']?.toString() ?? '',
      totalIncome:
          _asInt(updatedCycle['salaryAmount']) +
          _asInt(updatedCycle['extraIncomeAmount']),
      totalAllocated: totalAlloc,
    );

    return catId;
  }

  @override
  Future<void> updateCategory({
    required int categoryId,
    required String name,
    required CategoryBudgetType budgetType,
    required String iconName,
    required String colorHex,
    required int amount,
    int? dueDay,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Nama pos anggaran tidak boleh kosong.');
    }
    if (amount <= 0) {
      throw ArgumentError('Nominal pos harus lebih dari Rp 0.');
    }
    if (budgetType == CategoryBudgetType.monthly &&
        (dueDay == null || dueDay < 1 || dueDay > 31)) {
      throw ArgumentError('Tanggal jatuh tempo harus antara 1 sampai 31.');
    }

    final categorySnap = await _categoriesRef.child('$categoryId').get();
    if (!categorySnap.exists) throw StateError('Pos anggaran tidak ditemukan.');
    final activeCycle = await _getOrCreateActiveCycleMap(DateTime.now());
    final cycleId = _asInt(activeCycle['id']);
    final isMonthly = budgetType == CategoryBudgetType.monthly;
    await _userRef.update({
      'categories/$categoryId/name': trimmed,
      'categories/$categoryId/budgetType': isMonthly ? 'monthly' : 'daily',
      'categories/$categoryId/iconName': iconName,
      'categories/$categoryId/colorHex': colorHex,
      'categories/$categoryId/monthlyAmount': isMonthly ? amount : null,
      'categories/$categoryId/dueDay': isMonthly ? dueDay : null,
      'categories/$categoryId/updatedAt': DateTime.now().toIso8601String(),
      'cycles/$cycleId/allocations/$categoryId': isMonthly ? null : amount,
    });

    final updatedCycleSnap = await _cyclesRef.child('$cycleId').get();
    final updatedCycle = _asMap(updatedCycleSnap.value);
    final allocMap = _asMap(updatedCycle['allocations']);
    final totalAlloc = _sumDailyAllocations(
      allocMap,
      await _monthlyCategoryIds(),
    );

    await _syncUnallocatedToSavings(
      cycleId: cycleId,
      cycleLabel: updatedCycle['cycleLabel']?.toString() ?? '',
      totalIncome:
          _asInt(updatedCycle['salaryAmount']) +
          _asInt(updatedCycle['extraIncomeAmount']),
      totalAllocated: totalAlloc,
    );
  }

  @override
  Future<void> setCategoryArchived(int categoryId, bool archived) async {
    await _categoriesRef.child('$categoryId').update({
      'isArchived': archived,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> deleteCategory(int categoryId) async {
    final expSnap = await _expensesRef.get();
    final rawExps = _asMap(expSnap.value);
    for (final v in rawExps.values) {
      if (_asInt(_asMap(v)['categoryId']) == categoryId) {
        throw StateError(
          'Pos ini sudah memiliki riwayat pengeluaran dan tidak dapat dihapus.',
        );
      }
    }

    await _categoriesRef.child('$categoryId').remove();

    final activeCycle = await _getOrCreateActiveCycleMap(DateTime.now());
    final cycleId = _asInt(activeCycle['id']);
    await _cyclesRef.child('$cycleId/allocations/$categoryId').remove();

    final updatedCycleSnap = await _cyclesRef.child('$cycleId').get();
    final updatedCycle = _asMap(updatedCycleSnap.value);
    final allocMap = _asMap(updatedCycle['allocations']);
    final totalAlloc = _sumDailyAllocations(
      allocMap,
      await _monthlyCategoryIds(),
    );

    await _syncUnallocatedToSavings(
      cycleId: cycleId,
      cycleLabel: updatedCycle['cycleLabel']?.toString() ?? '',
      totalIncome:
          _asInt(updatedCycle['salaryAmount']) +
          _asInt(updatedCycle['extraIncomeAmount']),
      totalAllocated: totalAlloc,
    );
  }

  @override
  Future<void> saveCycleIncomeAndAllocations({
    required int cycleId,
    required int salaryAmount,
    required int extraIncomeAmount,
    required Map<int, int> categoryAllocations,
  }) async {
    if (salaryAmount < 0 || extraIncomeAmount < 0) {
      throw ArgumentError('Nominal gaji tidak boleh negatif.');
    }

    final cycleSnap = await _cyclesRef.child('$cycleId').get();
    final cycleData = _asMap(cycleSnap.value);
    final existingAllocs = _asMap(cycleData['allocations']);
    final monthlyIds = await _monthlyCategoryIds();

    final mergedAllocs = <String, int>{};
    for (final e in existingAllocs.entries) {
      if (!monthlyIds.contains(e.key)) {
        mergedAllocs[e.key] = _asInt(e.value);
      }
    }
    for (final e in categoryAllocations.entries) {
      if (!monthlyIds.contains('${e.key}')) {
        mergedAllocs['${e.key}'] = e.value < 0 ? 0 : e.value;
      }
    }

    final totalAllocated = _sumDailyAllocations(mergedAllocs, monthlyIds);

    await _cyclesRef.child('$cycleId').update({
      'salaryAmount': salaryAmount,
      'extraIncomeAmount': extraIncomeAmount,
      'allocations': mergedAllocs,
    });

    await _ensureWeeklyMakeupContribution(
      cycleId: cycleId,
      salaryAmount: salaryAmount,
    );

    await _syncUnallocatedToSavings(
      cycleId: cycleId,
      cycleLabel: cycleData['cycleLabel']?.toString() ?? '',
      totalIncome: salaryAmount + extraIncomeAmount,
      totalAllocated: totalAllocated,
    );
  }

  @override
  Future<void> transferAllocation({
    required int cycleId,
    required int fromCategoryId,
    required int toCategoryId,
    required int amount,
  }) async {
    if (amount <= 0 || fromCategoryId == toCategoryId) return;

    final categoriesSnap = await _categoriesRef.get();
    final categories = _asMap(categoriesSnap.value);
    if (categories['$fromCategoryId'] == null ||
        categories['$toCategoryId'] == null) {
      throw StateError('Pos anggaran tidak ditemukan.');
    }
    if (_asMap(categories['$fromCategoryId'])['budgetType'] == 'monthly' ||
        _asMap(categories['$toCategoryId'])['budgetType'] == 'monthly') {
      throw StateError('Tagihan bulanan tidak memakai alokasi pos harian.');
    }

    final fromSnap = await _cyclesRef
        .child('$cycleId/allocations/$fromCategoryId')
        .get();
    final toSnap = await _cyclesRef
        .child('$cycleId/allocations/$toCategoryId')
        .get();
    final currentFrom = _asInt(fromSnap.value);

    final expSnap = await _expensesRef.get();
    var spentFrom = 0;
    for (final v in _asMap(expSnap.value).values) {
      final item = _asMap(v);
      if (_asInt(item['cycleId']) == cycleId &&
          _asInt(item['categoryId']) == fromCategoryId) {
        spentFrom += _asInt(item['amount']);
      }
    }

    if ((currentFrom - spentFrom) < amount) {
      throw StateError('Sisa jatah pos asal tidak mencukupi.');
    }

    await _cyclesRef.child('$cycleId/allocations').update({
      '$fromCategoryId': currentFrom - amount,
      '$toCategoryId': _asInt(toSnap.value) + amount,
    });
  }

  @override
  Future<int> addExpense({
    required int categoryId,
    required int amount,
    String? note,
    required String spentDate,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Nominal pengeluaran harus lebih dari 0.');
    }
    final categorySnap = await _categoriesRef.child('$categoryId').get();
    if (!categorySnap.exists) throw StateError('Pos anggaran tidak ditemukan.');
    if (_asMap(categorySnap.value)['budgetType'] == 'monthly') {
      throw StateError(
        'Tagihan bulanan dibayar dari tabungan lewat Konfirmasi Pembayaran.',
      );
    }
    final activeCycle = await _getOrCreateActiveCycleMap(DateTime.now());
    final cycleId = _asInt(activeCycle['id']);
    final expenseId = _nextNumericId();

    await _expensesRef.child('$expenseId').set({
      'id': expenseId,
      'cycleId': cycleId,
      'categoryId': categoryId,
      'amount': amount,
      'note': note?.trim().isEmpty == true ? null : note?.trim(),
      'spentDate': spentDate,
      'createdAt': DateTime.now().toIso8601String(),
    });
    return expenseId;
  }

  @override
  Future<void> deleteExpense(int expenseId) async {
    await _expensesRef.child('$expenseId').remove();
  }

  @override
  Future<PaydayRolloverResult> confirmPaydayAndStartNewCycle({
    required int newSalaryAmount,
    required String receivedDate,
    required bool copyPreviousAllocations,
    String? customCycleLabel,
  }) async {
    final now = DateTime.now();
    final settings = await getPaydaySettings();
    final targetPeriod = _resolvePeriodFromDevice(settings, now);
    final activeCycle = await _getOrCreateActiveCycleMap(now, settings);
    final oldCycleId = _asInt(activeCycle['id']);
    final oldLabel = activeCycle['cycleLabel']?.toString() ?? 'Siklus Lalu';
    final oldIncome =
        _asInt(activeCycle['salaryAmount']) +
        _asInt(activeCycle['extraIncomeAmount']);
    final monthlyIds = await _monthlyCategoryIds();
    final oldAllocs = Map<String, dynamic>.fromEntries(
      _asMap(activeCycle['allocations']).entries
          .where((entry) => !monthlyIds.contains(entry.key)),
    );

    final expSnap = await _expensesRef.get();
    final rawExps = _asMap(expSnap.value);
    var dailySpent = 0;
    for (final v in rawExps.values) {
      final item = _asMap(v);
      if (_asInt(item['cycleId']) == oldCycleId &&
          !monthlyIds.contains('${_asInt(item['categoryId'])}')) {
        dailySpent += _asInt(item['amount']);
      }
    }
    final monthlyLegacySpent = await _sumMonthlyExpensesForCycle(
      oldCycleId,
      monthlyIds,
    );
    final oldMakeupContribution = await _weeklyMakeupContributionForCycle(
      oldCycleId,
    );

    final totalAllocated = _sumDailyAllocations(oldAllocs, monthlyIds);

    // Sesuaikan sisa belum dijatah jika total pengeluaran melebihi alokasi pos
    final overbudget = dailySpent > totalAllocated
        ? dailySpent - totalAllocated
        : 0;
    final adjustedUnallocated =
        (oldIncome -
                totalAllocated -
                overbudget -
                monthlyLegacySpent -
                oldMakeupContribution)
            .clamp(0, oldIncome)
            .toInt();
    final unallocKey = 'auto_unalloc_$oldCycleId';
    if (adjustedUnallocated > 0) {
      await _savingsRef.child(unallocKey).set({
        'id': oldCycleId,
        'sourceCycleId': oldCycleId,
        'type': 'unallocated_auto_save',
        'amount': adjustedUnallocated,
        'note': 'Sisa gaji belum dijatah ($oldLabel)',
        'createdAt': now.toIso8601String(),
      });
    } else {
      await _savingsRef.child(unallocKey).remove();
    }

    // Sisa amplop pos anggaran yang tidak terpakai dipindahkan ke tabungan
    final unusedEnvelope = totalAllocated - dailySpent;
    final rolloverAmount = unusedEnvelope > 0 ? unusedEnvelope : 0;

    await _cyclesRef.child('$oldCycleId').update({
      'status': 'closed',
      'endDate': receivedDate,
      'rolloverToSavingsAmount': rolloverAmount + adjustedUnallocated,
    });

    if (rolloverAmount > 0) {
      final entryId = _nextNumericId();
      await _savingsRef.child('$entryId').set({
        'id': entryId,
        'sourceCycleId': oldCycleId,
        'type': 'auto_rollover',
        'amount': rolloverAmount,
        'note': 'Sisa pos anggaran ($oldLabel)',
        'createdAt': now.toIso8601String(),
      });
    }

    // Jika konfirmasi dilakukan lebih awal sebelum rentang bulanan, majukan ke bulan target berikutnya
    var nextKey = targetPeriod.periodKey;
    var nextLabel = targetPeriod.cycleLabel;
    if (settings.mode == PaydayMode.monthly &&
        !targetPeriod.isInMonthlyWindow &&
        !targetPeriod.isAfterMonthlyWindow) {
      final mStr = now.month.toString().padLeft(2, '0');
      nextKey = 'M_${now.year}-$mStr';
      nextLabel =
          'Bulanan (${_fullMonth(now.month)} ${now.year} • Tgl ${settings.monthlyRangeStart}-${settings.monthlyRangeEnd})';
    }

    final newCycleId = _nextNumericId() + 1;
    final finalLabel =
        (customCycleLabel != null && customCycleLabel.trim().isNotEmpty)
        ? customCycleLabel.trim()
        : nextLabel;

    final newAllocs = copyPreviousAllocations
        ? oldAllocs.map((k, v) => MapEntry(k, _asInt(v)))
        : <String, int>{};

    await _cyclesRef.child('$newCycleId').set({
      'id': newCycleId,
      'periodKey': nextKey,
      'cycleLabel': finalLabel,
      'startDate': receivedDate,
      'salaryAmount': newSalaryAmount,
      'extraIncomeAmount': 0,
      'status': 'active',
      'allocations': newAllocs,
      'createdAt': now.toIso8601String(),
    });

    await _ensureWeeklyMakeupContribution(
      cycleId: newCycleId,
      salaryAmount: newSalaryAmount,
    );

    final newTotalAllocated = newAllocs.values.fold<int>(
      0,
      (sum, v) => sum + v,
    );

    await _syncUnallocatedToSavings(
      cycleId: newCycleId,
      cycleLabel: finalLabel,
      totalIncome: newSalaryAmount,
      totalAllocated: newTotalAllocated,
    );

    final dash = await getActiveCycleDashboard(now: now);
    return PaydayRolloverResult(
      closedCycleId: oldCycleId,
      rolledOverToSavings: rolloverAmount + adjustedUnallocated,
      newTotalSavingsBalance: dash.totalSavingsBalance,
      newActiveCycleId: newCycleId,
    );
  }

  @override
  Future<List<SavingsEntry>> getSavingsHistory() async {
    final snap = await _savingsRef.get();
    final raw = _asMap(snap.value);
    final entries = raw.values.map((v) {
      final r = _asMap(v);
      final type = switch (r['type']?.toString()) {
        'unallocated_auto_save' => SavingsEntryType.unallocatedAutoSave,
        'manual_deposit' => SavingsEntryType.manualDeposit,
        'manual_withdraw' => SavingsEntryType.manualWithdraw,
        'scheduled_monthly_payment' => SavingsEntryType.scheduledPayment,
        _ => SavingsEntryType.autoRollover,
      };
      return SavingsEntry(
        id: _asInt(r['id']),
        sourceCycleId: r['sourceCycleId'] == null
            ? null
            : _asInt(r['sourceCycleId']),
        type: type,
        amount: _asInt(r['amount']),
        targetCategoryId: r['targetCategoryId'] == null
            ? null
            : _asInt(r['targetCategoryId']),
        targetCategoryName: r['targetCategoryName']?.toString(),
        note: r['note']?.toString(),
        createdAt: r['createdAt']?.toString() ?? '',
      );
    }).toList();

    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries;
  }

  @override
  Future<List<MakeupSavingsItem>> getMakeupItems() async {
    var snapshot = await _makeupItemsRef.get();
    if (!snapshot.exists) {
      final initializedSnapshot = await _settingsRef
          .child('makeupItemsInitialized')
          .get();
      if (initializedSnapshot.value != true) {
        final now = DateTime.now().toIso8601String();
        const defaultItems = <String, String>{
          'default_bedak': 'Bedak',
          'default_lipstik': 'Lipstik',
          'default_maskara': 'Maskara',
          'default_blush_on': 'Blush On',
          'default_sunscreen': 'Sunscreen',
        };
        final updates = <String, Object?>{
          'settings/makeupItemsInitialized': true,
        };
        for (final item in defaultItems.entries) {
          updates['makeup_items/${item.key}'] = {
            'name': item.value,
            'createdAt': now,
          };
        }
        await _userRef.update(updates);
        snapshot = await _makeupItemsRef.get();
      }
    }

    final rawItems = _asMap(snapshot.value);
    final items =
        rawItems.entries
            .map((entry) {
              final data = _asMap(entry.value);
              final name = data['name']?.toString().trim() ?? '';
              if (name.isEmpty) return null;
              return MakeupSavingsItem(id: entry.key, name: name);
            })
            .whereType<MakeupSavingsItem>()
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return items;
  }

  @override
  Future<void> createMakeupItem({required String name}) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Nama perlengkapan Makeup wajib diisi.');
    }

    final items = await getMakeupItems();
    if (items.any(
      (item) => item.name.toLowerCase() == trimmedName.toLowerCase(),
    )) {
      throw StateError('Perlengkapan dengan nama itu sudah ada.');
    }

    final id = 'item_${_nextNumericId()}';
    await _makeupItemsRef.child(id).set({
      'name': trimmedName,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> updateMakeupItem({
    required String id,
    required String name,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Nama perlengkapan Makeup wajib diisi.');
    }

    final items = await getMakeupItems();
    final itemSnapshot = await _makeupItemsRef.child(id).get();
    if (!itemSnapshot.exists) {
      throw StateError('Perlengkapan Makeup tidak ditemukan.');
    }
    if (items.any(
      (item) =>
          item.id != id && item.name.toLowerCase() == trimmedName.toLowerCase(),
    )) {
      throw StateError('Perlengkapan dengan nama itu sudah ada.');
    }

    await _makeupItemsRef.child(id).update({
      'name': trimmedName,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> deleteMakeupItem({required String id}) async {
    await _makeupItemsRef.child(id).remove();
  }

  @override
  Future<MakeupSavingsSummary> getMakeupSavingsSummary({DateTime? now}) async {
    final effectiveNow = now ?? DateTime.now();
    final paydaySettings = await getPaydaySettings();
    final settingSnapshot = await _settingsRef
        .child('makeupWeeklyContribution')
        .get();
    final ledgerSnapshot = await _makeupLedgerRef.get();
    final rawEntries = _asMap(ledgerSnapshot.value);
    final entries = <MakeupSavingsEntry>[];
    final monthlyTotals = <String, Map<String, int>>{};
    var balance = 0;

    for (final entry in rawEntries.entries) {
      final data = _asMap(entry.value);
      final type = switch (data['type']?.toString()) {
        'weekly_contribution' =>
          MakeupSavingsTransactionType.weeklyContribution,
        'purchase' => MakeupSavingsTransactionType.purchase,
        _ => null,
      };
      if (type == null) continue;

      final amount = _asInt(data['amount']);
      final createdAt = data['createdAt']?.toString() ?? '';
      var periodKey = data['periodKey']?.toString() ?? '';
      if (periodKey.isEmpty) {
        final parsedDate = DateTime.tryParse(createdAt);
        if (parsedDate != null) periodKey = _monthKey(parsedDate);
      }
      final entryModel = MakeupSavingsEntry(
        id: entry.key,
        type: type,
        amount: amount,
        periodKey: periodKey,
        cycleId: data['cycleId'] == null ? null : _asInt(data['cycleId']),
        itemName: data['itemName']?.toString(),
        note: data['note']?.toString(),
        createdAt: createdAt,
      );
      entries.add(entryModel);

      final totals = monthlyTotals.putIfAbsent(
        periodKey,
        () => {'contributed': 0, 'spent': 0},
      );
      if (type == MakeupSavingsTransactionType.weeklyContribution) {
        balance += amount;
        totals['contributed'] = totals['contributed']! + amount;
      } else {
        balance -= amount;
        totals['spent'] = totals['spent']! + amount;
      }
    }

    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final currentMonth = _monthKey(effectiveNow);
    final currentMonthTotals =
        monthlyTotals[currentMonth] ?? const <String, int>{};
    final monthlySummaries =
        monthlyTotals.entries
            .where((entry) => entry.key.isNotEmpty)
            .map(
              (entry) => MakeupMonthSummary(
                periodKey: entry.key,
                contributed: entry.value['contributed'] ?? 0,
                spent: entry.value['spent'] ?? 0,
              ),
            )
            .toList()
          ..sort((a, b) => b.periodKey.compareTo(a.periodKey));

    return MakeupSavingsSummary(
      isWeeklyIncome: paydaySettings.mode == PaydayMode.weekly,
      weeklyContributionAmount: _asInt(settingSnapshot.value),
      balance: balance,
      currentMonthContributed: currentMonthTotals['contributed'] ?? 0,
      currentMonthSpent: currentMonthTotals['spent'] ?? 0,
      entries: entries,
      monthlySummaries: monthlySummaries,
    );
  }

  @override
  Future<void> setMakeupWeeklyContribution({required int amount}) async {
    if (amount < 0) {
      throw ArgumentError('Nominal sisihan tidak boleh negatif.');
    }

    final paydaySettings = await getPaydaySettings();
    if (paydaySettings.mode != PaydayMode.weekly) {
      throw StateError(
        'Tabungan Makeup hanya aktif untuk siklus pendapatan mingguan.',
      );
    }

    final now = DateTime.now();
    final activeCycle = await _getOrCreateActiveCycleMap(now, paydaySettings);
    final cycleId = _asInt(activeCycle['id']);
    final salaryAmount = _asInt(activeCycle['salaryAmount']);
    final existingContribution = await _weeklyMakeupContributionForCycle(
      cycleId,
    );
    if (salaryAmount > 0 && existingContribution == 0 && amount > 0) {
      final allocations = _asMap(activeCycle['allocations']);
      final monthlyIds = await _monthlyCategoryIds();
      final dailyAllocated = _sumDailyAllocations(allocations, monthlyIds);
      final monthlySpent = await _sumMonthlyExpensesForCycle(
        cycleId,
        monthlyIds,
      );
      final available = (salaryAmount - dailyAllocated - monthlySpent)
          .clamp(0, salaryAmount)
          .toInt();
      if (amount > available) {
        throw StateError(
          'Nominal sisihan melebihi sisa gaji mingguan setelah jatah harian. '
          'Maksimal saat ini ${CurrencyFormatter.formatRupiah(available)}.',
        );
      }
    }

    await _settingsRef.child('makeupWeeklyContribution').set(amount);
    if (salaryAmount > 0) {
      await _ensureWeeklyMakeupContribution(
        cycleId: cycleId,
        salaryAmount: salaryAmount,
      );
      await _syncUnallocatedToSavings(
        cycleId: cycleId,
        cycleLabel: activeCycle['cycleLabel']?.toString() ?? '',
        totalIncome: salaryAmount + _asInt(activeCycle['extraIncomeAmount']),
        totalAllocated: _sumDailyAllocations(
          _asMap(activeCycle['allocations']),
          await _monthlyCategoryIds(),
        ),
      );
    }
  }

  @override
  Future<void> purchaseMakeupItem({
    required String itemName,
    required int amount,
    String? note,
  }) async {
    final trimmedName = itemName.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Nama perlengkapan Makeup wajib diisi.');
    }
    if (amount <= 0) {
      throw ArgumentError('Nominal pembelian harus lebih dari Rp 0.');
    }

    final paydaySettings = await getPaydaySettings();
    if (paydaySettings.mode != PaydayMode.weekly) {
      throw StateError(
        'Tabungan Makeup hanya aktif untuk siklus pendapatan mingguan.',
      );
    }
    final summary = await getMakeupSavingsSummary();
    if (summary.balance < amount) {
      throw StateError(
        'Saldo Makeup kurang '
        '${CurrencyFormatter.formatRupiah(amount - summary.balance)}.',
      );
    }

    final now = DateTime.now();
    final id = _nextNumericId();
    await _makeupLedgerRef.child('purchase_$id').set({
      'type': 'purchase',
      'amount': amount,
      'itemName': trimmedName,
      'periodKey': _monthKey(now),
      'note': note?.trim().isEmpty == true ? null : note?.trim(),
      'createdAt': now.toIso8601String(),
    });
  }

  @override
  Future<void> payMonthlyObligation({required int categoryId}) async {
    final now = DateTime.now();
    final categorySnap = await _categoriesRef.child('$categoryId').get();
    if (!categorySnap.exists) {
      throw StateError('Tagihan bulanan tidak ditemukan.');
    }

    final category = _asMap(categorySnap.value);
    if (category['budgetType'] != 'monthly') {
      throw StateError('Pos ini bukan tagihan bulanan.');
    }
    if (category['isArchived'] == true || _asInt(category['isArchived']) == 1) {
      throw StateError('Tagihan ini sudah diarsipkan.');
    }

    final amount = _asInt(
      category['monthlyAmount'],
      _asInt(category['amount']),
    );
    final dueDay = _asInt(category['dueDay']);
    if (amount <= 0 || dueDay < 1 || dueDay > 31) {
      throw StateError('Nominal atau tanggal jatuh tempo tagihan belum valid.');
    }
    final effectiveDueDay = _effectiveDayOfMonth(now.year, now.month, dueDay);
    if (now.day < effectiveDueDay) {
      throw StateError('Tagihan ini belum jatuh tempo.');
    }

    final periodKey = _monthPeriodKey(now);
    final entryKey = 'monthly_${categoryId}_${periodKey.replaceAll('-', '')}';
    final paymentRef = _savingsRef.child(entryKey);
    if ((await paymentRef.get()).exists) {
      throw StateError('Tagihan ini sudah dibayar bulan ini.');
    }

    final savingsSnap = await _savingsRef.get();
    final savings = _asMap(savingsSnap.value);
    var balance = 0;
    for (final value in savings.values) {
      final entry = _asMap(value);
      final entryAmount = _asInt(entry['amount']);
      final type = entry['type']?.toString();
      if (type == 'manual_withdraw' || type == 'scheduled_monthly_payment') {
        balance -= entryAmount;
      } else {
        balance += entryAmount;
      }
    }
    if (balance < amount) {
      throw StateError(
        'Saldo tabungan tidak cukup. Dibutuhkan ${amount - balance} lagi.',
      );
    }

    final id = _nextNumericId();
    await paymentRef.set({
      'id': id,
      'type': 'scheduled_monthly_payment',
      'amount': amount,
      'targetCategoryId': categoryId,
      'targetCategoryName': category['name']?.toString() ?? 'Tagihan Bulanan',
      'categoryId': categoryId,
      'periodKey': periodKey,
      'note': 'Pembayaran bulanan • $periodKey',
      'createdAt': now.toIso8601String(),
    });
  }

  @override
  Future<void> addManualSavingsTransaction({
    required bool isDeposit,
    required int amount,
    int? targetCategoryId,
    String? targetCategoryName,
    String? note,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Nominal mutasi tabungan harus lebih dari 0.');
    }

    final now = DateTime.now();
    int? activeCycleId;

    if (!isDeposit) {
      final dash = await getActiveCycleDashboard(now: now);
      if (dash.totalSavingsBalance < amount) {
        throw StateError('Saldo tabungan tidak mencukupi.');
      }
      activeCycleId = dash.cycleId;

      if (targetCategoryId != null) {
        final categorySnap = await _categoriesRef
            .child('$targetCategoryId')
            .get();
        if (!categorySnap.exists ||
            _asMap(categorySnap.value)['budgetType'] == 'monthly') {
          throw StateError(
            'Penarikan manual hanya bisa ditujukan ke pos harian.',
          );
        }
        final allocSnap = await _cyclesRef
            .child('$activeCycleId/allocations/$targetCategoryId')
            .get();
        final currentAlloc = _asInt(allocSnap.value);
        await _cyclesRef
            .child('$activeCycleId/allocations/$targetCategoryId')
            .set(currentAlloc + amount);
      }
    }

    final id = _nextNumericId();
    await _savingsRef.child('$id').set({
      'id': id,
      'sourceCycleId': ?activeCycleId,
      'type': isDeposit ? 'manual_deposit' : 'manual_withdraw',
      'amount': amount,
      'targetCategoryId': ?targetCategoryId,
      if (targetCategoryName != null && targetCategoryName.trim().isNotEmpty)
        'targetCategoryName': targetCategoryName.trim(),
      'note': note?.trim().isEmpty == true ? null : note?.trim(),
      'createdAt': now.toIso8601String(),
    });
  }

  static String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _fullMonth(int month) {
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
    return months[(month - 1).clamp(0, 11)];
  }

  static String _shortMonth(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return months[(month - 1).clamp(0, 11)];
  }
}
