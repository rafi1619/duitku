enum SavingsEntryType {
  unallocatedAutoSave,
  autoRollover,
  manualDeposit,
  manualWithdraw,
  scheduledPayment,
}

class SavingsEntry {
  final int id;
  final int? sourceCycleId;
  final SavingsEntryType type;
  final int amount;
  final int? targetCategoryId;
  final String? targetCategoryName;
  final String? note;
  final String createdAt;

  const SavingsEntry({
    required this.id,
    this.sourceCycleId,
    required this.type,
    required this.amount,
    this.targetCategoryId,
    this.targetCategoryName,
    this.note,
    required this.createdAt,
  });

  bool get isCredit =>
      type == SavingsEntryType.unallocatedAutoSave ||
      type == SavingsEntryType.autoRollover ||
      type == SavingsEntryType.manualDeposit;
}
