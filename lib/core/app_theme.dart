import 'package:flutter/material.dart';

final ValueNotifier<ThemeMode> appThemeMode = ValueNotifier<ThemeMode>(ThemeMode.dark);

class AppColors {
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
  static Color bg(BuildContext context) => isDark(context) ? const Color(0xFF050B14) : const Color(0xFFF2F6F9);
  static Color navBar(BuildContext context) => isDark(context) ? const Color(0xFF0A111C) : Colors.white;
  static Color cardBg(BuildContext context) => isDark(context) ? const Color(0xFF0D1522) : Colors.white;
  static Color circleBg(BuildContext context) => isDark(context) ? const Color(0xFF152033) : const Color(0xFFE2E8F0);
  static Color textMain(BuildContext context) => isDark(context) ? Colors.white : const Color(0xFF1A202C);
  static Color textMedium(BuildContext context) => isDark(context) ? Colors.white70 : const Color(0xFF4A5568);
  static Color textSub(BuildContext context) => isDark(context) ? Colors.white54 : const Color(0xFF718096);
  static Color textMuted(BuildContext context) => isDark(context) ? Colors.white38 : const Color(0xFFA0AEC0);
  static Color border(BuildContext context) => isDark(context) ? Colors.white12 : const Color(0xFFCBD5E0);

  static Color get neonGreen => const Color(0xFF00FF87);
  static Color get neonBlue => const Color(0xFF00D2FF);
  static Color get neonPurple => const Color(0xFFB066FE);
  static Color get neonRed => const Color(0xFFFF3366);
}

// HEADER GLOBAL - identic cu ce aveai
Widget buildAppHeader(BuildContext context, {bool isDashboard = false, VoidCallback? onLogout}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Row(
        children: [
          Icon(Icons.monitor_heart, color: AppColors.neonGreen, size: 28),
          const SizedBox(width: 10),
          Text('BioAge', style: TextStyle(color: AppColors.neonGreen, fontWeight: FontWeight.bold, fontSize: 20, letterSpacing: 1.2)),
          Text(' Tracker', style: TextStyle(color: AppColors.textMain(context), fontWeight: FontWeight.bold, fontSize: 20)),
        ],
      ),
      Row(
        children: [
          IconButton(
            icon: Icon(AppColors.isDark(context) ? Icons.light_mode : Icons.dark_mode, color: AppColors.textMain(context)),
            onPressed: () {
              appThemeMode.value = AppColors.isDark(context) ? ThemeMode.light : ThemeMode.dark;
            },
          ),
          if (isDashboard)
            IconButton(
              icon: Icon(Icons.logout, color: AppColors.neonRed),
              onPressed: onLogout,
            ),
        ],
      ),
    ],
  );
}