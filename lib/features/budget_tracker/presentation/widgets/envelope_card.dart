import 'package:flutter/material.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../domain/entities/category_envelope.dart';

class EnvelopeCard extends StatelessWidget {
  final CategoryEnvelope envelope;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const EnvelopeCard({
    super.key,
    required this.envelope,
    required this.onTap,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final mutedText = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final baseColor = CategoryVisualHelper.parseHexColor(envelope.colorHex);
    final iconData = CategoryVisualHelper.getIcon(envelope.iconName);

    final (statusLabel, statusColor) = switch (envelope.status) {
      EnvelopeStatus.unallocated => (
        'Belum Dijatah',
        isDark ? Colors.grey.shade400 : Colors.grey.shade500,
      ),
      EnvelopeStatus.safe => ('Aman', const Color(0xFF10B981)),
      EnvelopeStatus.warning => ('Hampir Habis', const Color(0xFFF59E0B)),
      EnvelopeStatus.overbudget => ('Overbudget', const Color(0xFFEF4444)),
    };

    final progressValue = envelope.allocatedAmount <= 0
        ? (envelope.totalUsedAmount > 0 ? 1.0 : 0.0)
        : (envelope.totalUsedAmount / envelope.allocatedAmount).clamp(0.0, 1.0);

    final percentText = envelope.allocatedAmount <= 0
        ? (envelope.totalUsedAmount > 0 ? '100%' : '0%')
        : '${envelope.usagePercentage.clamp(0, 999).round()}%';

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: envelope.status == EnvelopeStatus.overbudget
              ? const Color(0xFFEF4444).withValues(alpha: 0.55)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFE2E8F0)),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: baseColor.withValues(
                          alpha: isDark ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(iconData, color: baseColor, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            envelope.categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${envelope.budgetTypeLabel} • Anggaran ${CurrencyFormatter.formatRupiah(envelope.allocatedAmount)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: mutedText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          CurrencyFormatter.formatRupiah(
                            envelope.remainingAmount,
                          ),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: envelope.remainingAmount < 0
                                ? const Color(0xFFEF4444)
                                : onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Sisa • $statusLabel',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (onEdit != null) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        tooltip: 'Edit Pos & Nominal',
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ],
                ),
                if (envelope.withdrawnFromSavings > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.savings_outlined,
                          size: 13,
                          color: Color(0xFFEF4444),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '-${CurrencyFormatter.formatRupiah(envelope.withdrawnFromSavings)} dari tabungan',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progressValue,
                    minHeight: 6,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : const Color(0xFFF1F5F9),
                    valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Belanja ${CurrencyFormatter.formatRupiah(envelope.spentAmount)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: mutedText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      percentText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
