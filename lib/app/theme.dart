import 'package:material_ui/material_ui.dart';

class Palette {
  static const parchment = Color(0xFFF2E6CC);
  static const parchmentDark = Color(0xFFE4D3AE);
  static const vellum = Color(0xFFFAF3E3);
  static const ink = Color(0xFF2B1D0E);
  static const inkSoft = Color(0xFF5C4630);
  static const crimson = Color(0xFF8E1F1F);
  static const gold = Color(0xFFB0841F);
  static const forest = Color(0xFF2F5A3A);
  static const royal = Color(0xFF26407A);
  static const border = Color(0xFFB79E74);

  static const stat = {
    'health': Color(0xFFB03A2E),
    'happiness': Color(0xFFC88A12),
    'wits': Color(0xFF2E5C9A),
    'charm': Color(0xFF9A3D7A),
    'strength': Color(0xFF6B4A2B),
    'piety': Color(0xFF3C7A5A),
  };
}

const displayFont = 'Cinzel';
const bodyFont = 'Garamond';

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.crimson,
      brightness: Brightness.light,
      surface: Palette.parchment,
      primary: Palette.crimson,
      secondary: Palette.gold,
    ),
    scaffoldBackgroundColor: Palette.parchment,
    fontFamily: bodyFont,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Palette.ink, displayColor: Palette.ink).copyWith(
          bodyMedium: const TextStyle(fontFamily: bodyFont, fontSize: 17, color: Palette.ink, height: 1.3),
          bodyLarge: const TextStyle(fontFamily: bodyFont, fontSize: 19, color: Palette.ink, height: 1.35),
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.parchmentDark,
      foregroundColor: Palette.ink,
      elevation: 0,
      titleTextStyle: TextStyle(fontFamily: displayFont, fontSize: 18, color: Palette.ink, fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.crimson,
        foregroundColor: Palette.vellum,
        textStyle: const TextStyle(fontFamily: displayFont, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.5),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        side: const BorderSide(color: Palette.border, width: 1.5),
        textStyle: const TextStyle(fontFamily: bodyFont, fontSize: 17, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Palette.vellum),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Palette.vellum),
  );
}

/// A parchment panel with an inked border.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.color = Palette.vellum});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Palette.border, width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 2))],
        ),
        child: child,
      );
}
