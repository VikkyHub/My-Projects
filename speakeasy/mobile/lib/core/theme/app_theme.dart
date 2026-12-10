import 'package:material_ui/material_ui.dart';

/// SpeakEasy brand palette and Material 3 themes.
class AppColors {
  const AppColors._();
  static const seed = Color(0xFF5B4BFF); // indigo-violet
  static const saffron = Color(0xFFFF8A3D);
  static const mint = Color(0xFF14C9A2);
  static const rose = Color(0xFFFF4D7D);
  static const sky = Color(0xFF2EA8FF);
  static const gold = Color(0xFFFFC233);

  static const heroGradient = LinearGradient(
    colors: [Color(0xFF5B4BFF), Color(0xFF8E5BFF), Color(0xFFFF6FA5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient soft(Color c) => LinearGradient(
        colors: [c, Color.lerp(c, Colors.white, 0.25)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Stable accent colour for a module / category id.
  static Color accentFor(String key) {
    const palette = [seed, saffron, mint, rose, sky, Color(0xFF9B5DE5), Color(0xFF00A6A6)];
    return palette[key.codeUnits.fold<int>(0, (a, b) => a + b) % palette.length];
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.seed, brightness: brightness);
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
    final isDark = brightness == Brightness.dark;
    return base.copyWith(
      scaffoldBackgroundColor: isDark ? const Color(0xFF0F0E17) : const Color(0xFFF6F5FF),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isDark ? const Color(0xFF1B1A26) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}

/// Maps the icon names used in content JSON to Material icons.
IconData iconFor(String name) => switch (name) {
      'wb_sunny' => Icons.wb_sunny_rounded,
      'work' => Icons.work_rounded,
      'business_center' => Icons.business_center_rounded,
      'flight' => Icons.flight_rounded,
      'shopping_bag' => Icons.shopping_bag_rounded,
      'restaurant' => Icons.restaurant_rounded,
      'family_restroom' => Icons.family_restroom_rounded,
      'emoji_emotions' => Icons.emoji_emotions_rounded,
      'health_and_safety' => Icons.health_and_safety_rounded,
      'devices' => Icons.devices_rounded,
      'badge' => Icons.badge_rounded,
      'groups' => Icons.groups_rounded,
      'apartment' => Icons.apartment_rounded,
      'handshake' => Icons.handshake_rounded,
      'supervisor_account' => Icons.supervisor_account_rounded,
      'shopping_cart' => Icons.shopping_cart_rounded,
      'confirmation_number' => Icons.confirmation_number_rounded,
      'luggage' => Icons.luggage_rounded,
      'restaurant_menu' => Icons.restaurant_menu_rounded,
      'call' => Icons.call_rounded,
      'directions_run' => Icons.directions_run_rounded,
      'palette' => Icons.palette_rounded,
      'schedule' => Icons.schedule_rounded,
      'home' => Icons.home_rounded,
      'school' => Icons.school_rounded,
      'park' => Icons.park_rounded,
      'accessibility_new' => Icons.accessibility_new_rounded,
      'location_city' => Icons.location_city_rounded,
      'checkroom' => Icons.checkroom_rounded,
      'pets' => Icons.pets_rounded,
      'sports_cricket' => Icons.sports_cricket_rounded,
      'account_balance' => Icons.account_balance_rounded,
      _ => Icons.auto_awesome_rounded,
    };
