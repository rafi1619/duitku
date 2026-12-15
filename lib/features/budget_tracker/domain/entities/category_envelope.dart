enum CategoryBudgetType {
  daily, // Pengeluaran harian
  monthly, // Pengeluaran bulanan
}

enum EnvelopeStatus {
  unallocated, // Jatah 0
  safe, // Pemakaian < 80%
  warning, // Pemakaian 80% - 100%
  overbudget, // Pemakaian > 100% atau minus
}

class CategoryEnvelope {
  final int categoryId;
  final String categoryName;
  final CategoryBudgetType budgetType;
  final String iconName;
  final String colorHex;
  final int sortOrder;
  final bool isArchived;
  final int allocatedAmount; // Anggaran awal siklus (Rp)
  final int monthlyAmount; // Tagihan bulanan yang dibayar dari tabungan
  final int? dueDay; // Tanggal jatuh tempo 1–31
  final bool isDue;
  final bool isPaidThisMonth;
  final String? paidPeriodKey;
  final int spentAmount; // Total pengeluaran tercatat (Rp)
  final int
  withdrawnFromSavings; // Total penarikan dari tabungan untuk pos ini (Rp)

  const CategoryEnvelope({
    required this.categoryId,
    required this.categoryName,
    required this.budgetType,
    required this.iconName,
    required this.colorHex,
    required this.sortOrder,
    required this.isArchived,
    required this.allocatedAmount,
    this.monthlyAmount = 0,
    this.dueDay,
    this.isDue = false,
    this.isPaidThisMonth = false,
    this.paidPeriodKey,
    required this.spentAmount,
    this.withdrawnFromSavings = 0,
  });

  bool get isMonthly => budgetType == CategoryBudgetType.monthly;

  String get budgetTypeLabel =>
      budgetType == CategoryBudgetType.monthly ? 'Bulanan' : 'Harian';

  /// Total beban pada pos = pengeluaran tercatat + minus penarikan tabungan
  int get totalUsedAmount => spentAmount + withdrawnFromSavings;

  /// Sisa bersih pos setelah dikurangi pengeluaran & minus penarikan tabungan
  int get remainingAmount =>
      allocatedAmount - spentAmount - withdrawnFromSavings;

  double get usagePercentage {
    if (allocatedAmount <= 0) {
      return totalUsedAmount > 0 ? 100.0 : 0.0;
    }
    return (totalUsedAmount / allocatedAmount) * 100.0;
  }

  EnvelopeStatus get status {
    if (remainingAmount < 0) return EnvelopeStatus.overbudget;
    if (allocatedAmount <= 0) return EnvelopeStatus.unallocated;
    final pct = usagePercentage;
    if (pct > 100.0) return EnvelopeStatus.overbudget;
    if (pct >= 80.0) return EnvelopeStatus.warning;
    return EnvelopeStatus.safe;
  }
}
