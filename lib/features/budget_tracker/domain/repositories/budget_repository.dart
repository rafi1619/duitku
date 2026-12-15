import '../entities/active_cycle_dashboard.dart';
import '../entities/category_envelope.dart';
import '../entities/makeup_savings_item.dart';
import '../entities/makeup_savings_summary.dart';
import '../entities/payday_settings.dart';
import '../entities/savings_entry.dart';

abstract class BudgetRepository {
  Stream<ActiveCycleDashboard> watchActiveCycleDashboard(DateTime now);
  Future<ActiveCycleDashboard> getActiveCycleDashboard({DateTime? now});
  Future<PaydayRolloverResult?> syncCycleWithDeviceTime(DateTime now);

  Future<PaydaySettings> getPaydaySettings();
  Future<void> updatePaydaySettings(PaydaySettings settings);

  Future<void> updateCycleSalary({
    required int cycleId,
    required int salaryAmount,
    int extraIncomeAmount = 0,
  });

  Future<int> createCategory({
    required String name,
    required CategoryBudgetType budgetType,
    required String iconName,
    required String colorHex,
    required int amount,
    int? dueDay,
  });

  Future<void> updateCategory({
    required int categoryId,
    required String name,
    required CategoryBudgetType budgetType,
    required String iconName,
    required String colorHex,
    required int amount,
    int? dueDay,
  });

  Future<void> setCategoryArchived(int categoryId, bool archived);
  Future<void> deleteCategory(int categoryId);

  Future<void> saveCycleIncomeAndAllocations({
    required int cycleId,
    required int salaryAmount,
    required int extraIncomeAmount,
    required Map<int, int> categoryAllocations,
  });

  Future<void> transferAllocation({
    required int cycleId,
    required int fromCategoryId,
    required int toCategoryId,
    required int amount,
  });

  Future<int> addExpense({
    required int categoryId,
    required int amount,
    String? note,
    required String spentDate,
  });

  Future<void> deleteExpense(int expenseId);

  Future<PaydayRolloverResult> confirmPaydayAndStartNewCycle({
    required int newSalaryAmount,
    required String receivedDate,
    required bool copyPreviousAllocations,
    String? customCycleLabel,
  });

  Future<List<SavingsEntry>> getSavingsHistory();
  Future<void> payMonthlyObligation({required int categoryId});
  Future<List<MakeupSavingsItem>> getMakeupItems();
  Future<void> createMakeupItem({required String name});
  Future<void> updateMakeupItem({required String id, required String name});
  Future<void> deleteMakeupItem({required String id});
  Future<MakeupSavingsSummary> getMakeupSavingsSummary({DateTime? now});
  Future<void> setMakeupWeeklyContribution({required int amount});
  Future<void> purchaseMakeupItem({
    required String itemName,
    required int amount,
    String? note,
  });
  Future<void> addManualSavingsTransaction({
    required bool isDeposit,
    required int amount,
    int? targetCategoryId,
    String? targetCategoryName,
    String? note,
  });
}
