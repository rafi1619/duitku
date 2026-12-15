enum PaydayMode { monthly, weekly }

class PaydaySettings {
  final bool isConfigured;
  final PaydayMode mode;
  final int monthlyRangeStart; // 1..31 (misal: 20)
  final int monthlyRangeEnd; // 1..31 (misal: 23)
  final int weeklyPayday; // 1 = Senin .. 7 = Minggu

  const PaydaySettings({
    this.isConfigured = false,
    this.mode = PaydayMode.monthly,
    this.monthlyRangeStart = 20,
    this.monthlyRangeEnd = 23,
    this.weeklyPayday = 5,
  });

  String get modeLabel {
    if (mode == PaydayMode.weekly) {
      return 'Mingguan • Tiap ${weekdayName(weeklyPayday)}';
    }
    return 'Bulanan • Tgl $monthlyRangeStart-$monthlyRangeEnd';
  }

  static String weekdayName(int weekday) {
    const names = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    return names[(weekday - 1).clamp(0, 6)];
  }
}
