import 'package:flutter/material.dart';

/// Semantic colours used across the app for price movement.
abstract final class AppColors {
  static const gain = Color(0xFF26A69A);
  static const loss = Color(0xFFEF5350);
  static const neutral = Color(0xFF9E9E9E);

  static Color forSign(int sign) => switch (sign) {
        > 0 => gain,
        < 0 => loss,
        _ => neutral,
      };
}

abstract final class AppTheme {
  static const _seed = Color(0xFF3F51B5);

  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData light() => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(centerTitle: false),
      listTileTheme: const ListTileThemeData(dense: true),
      dividerTheme: DividerThemeData(
        space: 1,
        thickness: 0.5,
        color: scheme.outlineVariant,
      ),
    );
  }
}

/// Text styles for numbers. Tabular figures keep digits the same width,
/// so columns stay aligned and text does not jitter as prices tick.
abstract final class NumberStyles {
  static const _tabular = [FontFeature.tabularFigures()];

  static TextStyle primary(BuildContext context) =>
      Theme.of(context).textTheme.bodyLarge!.copyWith(
            fontFeatures: _tabular,
            fontWeight: FontWeight.w600,
          );

  static TextStyle secondary(BuildContext context) =>
      Theme.of(context).textTheme.bodySmall!.copyWith(fontFeatures: _tabular);
}
