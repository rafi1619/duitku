import 'package:flutter/material.dart';

class ResponsiveLayout {
  ResponsiveLayout._();

  static const double mobileBreakpoint = 600;
  static const double desktopWebBreakpoint = 840;
  static const double maxDesktopContentWidth = 1140;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < mobileBreakpoint;

  static bool isDesktopWeb(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopWebBreakpoint;
}

/// Pemetaan nama ikon string di database ke IconData Flutter
class CategoryVisualHelper {
  CategoryVisualHelper._();

  static const Map<String, IconData> availableIcons = {
    'restaurant': Icons.restaurant_rounded,
    'local_gas_station': Icons.local_gas_station_rounded,
    'receipt_long': Icons.receipt_long_rounded,
    'shopping_bag': Icons.shopping_bag_rounded,
    'local_cafe': Icons.local_cafe_rounded,
    'directions_car': Icons.directions_car_rounded,
    'home': Icons.home_rounded,
    'medical_services': Icons.medical_services_rounded,
    'school': Icons.school_rounded,
    'sports_esports': Icons.sports_esports_rounded,
    'payments': Icons.payments_rounded,
    'category': Icons.category_rounded,
  };

  static const List<String> availableColors = [
    '#3B82F6', // Blue
    '#10B981', // Emerald
    '#F59E0B', // Amber
    '#EF4444', // Red
    '#8B5CF6', // Purple
    '#EC4899', // Pink
    '#06B6D4', // Cyan
    '#F97316', // Orange
  ];

  static IconData getIcon(String iconName) {
    return availableIcons[iconName] ?? Icons.category_rounded;
  }

  static Color parseHexColor(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    return const Color(0xFF3B82F6);
  }
}
