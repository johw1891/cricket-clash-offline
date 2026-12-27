import 'package:material_ui/material_ui.dart';

/// Broadcast-inspired dark stadium visual system for Cricket Clash Offline.
class AppTheme {
  AppTheme._();

  static const Color bgDeep = Color(0xFF06120E);
  static const Color bgSurface = Color(0xFF0D221B);
  static const Color bgCard = Color(0xFF132E25);
  static const Color bgElevated = Color(0xFF1A3C31);
  static const Color emerald = Color(0xFF10B981);
  static const Color emeraldBright = Color(0xFF34D399);
  static const Color gold = Color(0xFFF59E0B);
  static const Color goldLight = Color(0xFFFDE68A);
  static const Color crimson = Color(0xFFEF4444);
  static const Color sky = Color(0xFF38BDF8);
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color borderSubtle = Color(0xFF234B3E);

  static ThemeData buildTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bgDeep,
      colorScheme: const ColorScheme.dark(
        primary: emerald,
        onPrimary: Color(0xFF032219),
        secondary: gold,
        onSecondary: Color(0xFF271700),
        surface: bgSurface,
        onSurface: textPrimary,
        error: crimson,
        onError: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: textPrimary,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: emerald,
          foregroundColor: const Color(0xFF042218),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            letterSpacing: 0.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: borderSubtle, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }
}

/// Constrains width cleanly on tablets/desktops while remaining edge-to-edge on phones.
class MobileResponsiveShell extends StatelessWidget {
  const MobileResponsiveShell({
    super.key,
    required this.child,
    this.maxWidth = 520,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= maxWidth) {
          return child;
        }
        return Container(
          color: const Color(0xFF030B08),
          alignment: Alignment.center,
          child: Container(
            width: maxWidth,
            decoration: BoxDecoration(
              color: AppTheme.bgDeep,
              border: Border.symmetric(
                vertical: BorderSide(
                  color: AppTheme.borderSubtle.withValues(alpha: 0.7),
                ),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 32,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: child,
          ),
        );
      },
    );
  }
}
