enum MakeupSavingsTransactionType { weeklyContribution, purchase }

class MakeupSavingsEntry {
  final String id;
  final MakeupSavingsTransactionType type;
  final int amount;
  final String periodKey;
  final int? cycleId;
  final String? itemName;
  final String? note;
  final String createdAt;

  const MakeupSavingsEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.periodKey,
    this.cycleId,
    this.itemName,
    this.note,
    required this.createdAt,
  });
}

class MakeupMonthSummary {
  final String periodKey;
  final int contributed;
  final int spent;

  const MakeupMonthSummary({
    required this.periodKey,
    required this.contributed,
    required this.spent,
  });

  int get netChange => contributed - spent;
}

class MakeupSavingsSummary {
  final bool isWeeklyIncome;
  final int weeklyContributionAmount;
  final int balance;
  final int currentMonthContributed;
  final int currentMonthSpent;
  final List<MakeupSavingsEntry> entries;
  final List<MakeupMonthSummary> monthlySummaries;

  const MakeupSavingsSummary({
    required this.isWeeklyIncome,
    required this.weeklyContributionAmount,
    required this.balance,
    required this.currentMonthContributed,
    required this.currentMonthSpent,
    required this.entries,
    required this.monthlySummaries,
  });
}
