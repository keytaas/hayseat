import 'package:flutter/material.dart';

/// Paleta azul de HaySeat. Claro y oscuro siguen al sistema (ThemeMode.system).
class AppTheme {
  static const seed = Color(0xFF2563EB);
  static const sky = Color(0xFF38BDF8);
  static const deep = Color(0xFF1E3A8A);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: b,
      primary: dark ? const Color(0xFF7AA8FF) : seed,
      secondary: dark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
      surface: dark ? const Color(0xFF0B1224) : const Color(0xFFF4F7FF),
      surfaceContainerLow: dark ? const Color(0xFF111A33) : Colors.white,
      surfaceContainer: dark ? const Color(0xFF16213F) : const Color(0xFFE9F0FF),
      surfaceContainerHigh: dark ? const Color(0xFF1C2A4D) : const Color(0xFFDDE7FF),
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: b);
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Colors.white : null),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }

  /// Degradado de marca, adaptado a claro/oscuro.
  static LinearGradient brandGradient(Brightness b) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: b == Brightness.dark
            ? const [Color(0xFF1E3A8A), Color(0xFF1D4ED8), Color(0xFF0369A1)]
            : const [Color(0xFF2563EB), Color(0xFF3B82F6), Color(0xFF38BDF8)],
      );

  /// Degradado de lo seleccionado (texto blanco encima en ambos modos).
  static LinearGradient selectedGradient(Brightness b) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: b == Brightness.dark
            ? const [Color(0xFF2563EB), Color(0xFF0EA5E9)]
            : const [Color(0xFF2563EB), Color(0xFF0284C7)],
      );
}
