class CategoryTypes {
  static const String daily = 'daily';
  static const String monthly = 'monthly';

  static String labelOf(String type) {
    return type == monthly ? 'Pengeluaran Bulanan' : 'Pengeluaran Harian';
  }

  static String shortLabelOf(String type) {
    return type == monthly ? 'Bulanan' : 'Harian';
  }
}

class ValidationException implements Exception {
  final String field;
  final String message;

  const ValidationException(this.field, this.message);

  @override
  String toString() => message;
}

class ExpenseInput {
  final int? categoryId;
  final int amount;
  final String? note;
  final String spentDate;

  const ExpenseInput({
    required this.categoryId,
    required this.amount,
    this.note,
    required this.spentDate,
  });

  void validate() {
    if (categoryId == null || categoryId! <= 0) {
      throw const ValidationException(
        'category_id',
        'Pilih kategori pengeluaran terlebih dahulu.',
      );
    }
    if (amount <= 0) {
      throw const ValidationException(
        'amount',
        'Nominal pengeluaran harus lebih dari Rp 0.',
      );
    }
    if (spentDate.trim().isEmpty) {
      throw const ValidationException(
        'spent_date',
        'Tanggal transaksi wajib diisi.',
      );
    }
  }
}

class AllocationInput {
  final int categoryId;
  final int allocatedAmount;

  const AllocationInput({
    required this.categoryId,
    required this.allocatedAmount,
  });

  void validate() {
    if (allocatedAmount < 0) {
      throw const ValidationException(
        'allocated_amount',
        'Jatah anggaran tidak boleh negatif.',
      );
    }
  }
}

class PaydaySettingsInput {
  final String paydayMode;
  final int paydayFixedDay;
  final int paydayRangeStart;
  final int paydayRangeEnd;

  const PaydaySettingsInput({
    required this.paydayMode,
    required this.paydayFixedDay,
    required this.paydayRangeStart,
    required this.paydayRangeEnd,
  });

  void validate() {
    if (paydayMode != 'range' && paydayMode != 'fixed') {
      throw const ValidationException(
        'payday_mode',
        'Mode gajian tidak valid.',
      );
    }
    if (paydayFixedDay < 1 || paydayFixedDay > 28) {
      throw const ValidationException(
        'payday_fixed_day',
        'Tanggal gajian tetap harus antara 1 sampai 28.',
      );
    }
    if (paydayRangeStart < 1 ||
        paydayRangeStart > 31 ||
        paydayRangeEnd < 1 ||
        paydayRangeEnd > 31) {
      throw const ValidationException(
        'payday_range',
        'Rentang tanggal harus antara 1 sampai 31.',
      );
    }
    if (paydayRangeStart > paydayRangeEnd) {
      throw const ValidationException(
        'payday_range',
        'Tanggal awal tidak boleh lebih besar dari tanggal akhir.',
      );
    }
  }
}

class CategoryEnvelope {
  final int categoryId;
  final String categoryName;
  final String categoryType;
  final String iconName;
  final String colorHex;
  final bool isArchived;
  final int allocatedAmount;
  final int spentAmount;
  final int remainingAmount;
  final double usagePercentage;
  final String status;

  const CategoryEnvelope({
    required this.categoryId,
    required this.categoryName,
    this.categoryType = CategoryTypes.daily,
    required this.iconName,
    required this.colorHex,
    this.isArchived = false,
    required this.allocatedAmount,
    required this.spentAmount,
    required this.remainingAmount,
    required this.usagePercentage,
    required this.status,
  });

  bool get isMonthly => categoryType == CategoryTypes.monthly;
  bool get isDaily => categoryType == CategoryTypes.daily;
}

class ActiveCycleDashboard {
  final bool showPaydayButton;
  final String paydayMode;
  final int paydayFixedDay;
  final int paydayRangeStart;
  final int paydayRangeEnd;
  final String configuredRange;
  final bool isOverdue;
  final int totalSavingsBalance;
  final int cycleId;
  final String cycleLabel;
  final String startDate;
  final int salaryAmount;
  final int extraIncomeAmount;
  final int totalIncome;
  final int totalAllocated;
  final int unallocatedIncome;
  final int totalSpent;
  final int totalRemainingCash;
  final List<CategoryEnvelope> envelopes;

  const ActiveCycleDashboard({
    required this.showPaydayButton,
    required this.paydayMode,
    required this.paydayFixedDay,
    required this.paydayRangeStart,
    required this.paydayRangeEnd,
    required this.configuredRange,
    required this.isOverdue,
    required this.totalSavingsBalance,
    required this.cycleId,
    required this.cycleLabel,
    required this.startDate,
    required this.salaryAmount,
    required this.extraIncomeAmount,
    required this.totalIncome,
    required this.totalAllocated,
    required this.unallocatedIncome,
    required this.totalSpent,
    required this.totalRemainingCash,
    required this.envelopes,
  });

  List<CategoryEnvelope> get dailyEnvelopes =>
      envelopes.where((e) => e.categoryType == CategoryTypes.daily).toList();

  List<CategoryEnvelope> get monthlyEnvelopes =>
      envelopes.where((e) => e.categoryType == CategoryTypes.monthly).toList();

  int get dailyAllocated =>
      dailyEnvelopes.fold<int>(0, (sum, e) => sum + e.allocatedAmount);

  int get dailySpent =>
      dailyEnvelopes.fold<int>(0, (sum, e) => sum + e.spentAmount);

  int get monthlyAllocated =>
      monthlyEnvelopes.fold<int>(0, (sum, e) => sum + e.allocatedAmount);

  int get monthlySpent =>
      monthlyEnvelopes.fold<int>(0, (sum, e) => sum + e.spentAmount);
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

class ExpenseRecordItem {
  final int id;
  final int categoryId;
  final String categoryName;
  final String categoryType;
  final String colorHex;
  final int amount;
  final String? note;
  final String spentDate;

  const ExpenseRecordItem({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    this.categoryType = CategoryTypes.daily,
    required this.colorHex,
    required this.amount,
    required this.note,
    required this.spentDate,
  });
}
