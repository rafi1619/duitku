import 'category_envelope.dart';
import 'payday_settings.dart';

class PaydayBannerState {
  final bool showPaydayButton;
  final PaydayMode mode;
  final String configuredRangeLabel;
  final bool isOverdue;

  const PaydayBannerState({
    required this.showPaydayButton,
    required this.mode,
    required this.configuredRangeLabel,
    required this.isOverdue,
  });
}

class ExpenseItem {
  final int id;
  final int categoryId;
  final String categoryName;
  final String categoryColorHex;
  final String categoryIconName;
  final int amount;
  final String? note;
  final String spentDate;

  const ExpenseItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.categoryColorHex,
    required this.categoryIconName,
    required this.amount,
    this.note,
    required this.spentDate,
  });
}

class ActiveCycleDashboard {
  final int cycleId;
  final String periodKey;
  final String cycleLabel;
  final String startDate;
  final int salaryAmount;
  final int extraIncomeAmount;
  final int totalAllocated;
  final int totalSpent;
  final int autoSavedFromUnallocated;
  final int totalSavingsBalance;
  final int weeklyMakeupContributionAmount;
  final bool isCycleConfigured;
  final PaydayBannerState paydayBanner;
  final List<CategoryEnvelope> envelopes;
  final List<ExpenseItem> recentExpenses;

  const ActiveCycleDashboard({
    required this.cycleId,
    required this.periodKey,
    required this.cycleLabel,
    required this.startDate,
    required this.salaryAmount,
    required this.extraIncomeAmount,
    required this.totalAllocated,
    required this.totalSpent,
    required this.autoSavedFromUnallocated,
    required this.totalSavingsBalance,
    this.weeklyMakeupContributionAmount = 0,
    required this.isCycleConfigured,
    required this.paydayBanner,
    required this.envelopes,
    required this.recentExpenses,
  });

  bool get hasSalary => salaryAmount > 0;
  int get totalIncome => salaryAmount + extraIncomeAmount;
  int get unallocatedIncome =>
      totalIncome - totalAllocated - weeklyMakeupContributionAmount;
  int get totalRemainingBudget => totalAllocated - totalSpent;
  int get totalRemainingCash =>
      totalIncome - totalSpent - weeklyMakeupContributionAmount;

  List<CategoryEnvelope> get monthlyEnvelopes =>
      envelopes.where((e) => e.isMonthly).toList();

  List<CategoryEnvelope> get dailyEnvelopes =>
      envelopes.where((e) => !e.isMonthly).toList();
}

class PaydayRolloverResult {
  final int closedCycleId;
  final int rolledOverToSavings;
  final int newTotalSavingsBalance;
  final int newActiveCycleId;

  const PaydayRolloverResult({
    required this.closedCycleId,
    required this.rolledOverToSavings,
    required this.newTotalSavingsBalance,
    required this.newActiveCycleId,
  });
}
