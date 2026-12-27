import 'package:flutter/material.dart';

import '../core/license.dart';

class Marchio {
  static const blu = Color(0xFF1D3A8A);
  static const arancio = Color(0xFFF28C38);
  static const carta = Color(0xFFFFF8F0);
  static const inchiostro = Color(0xFF14213D);
  static const tenue = Color(0xFF56607A);
  static const verde = Color(0xFF1E7B4F);
  static const rosso = Color(0xFFB3261E);
  static const ambra = Color(0xFF9A4F0B);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Marchio.blu,
      primary: Marchio.blu,
      secondary: Marchio.arancio,
      surface: Marchio.carta,
      onSurface: Marchio.inchiostro,
    ),
    fontFamily: 'Sora',
    scaffoldBackgroundColor: Marchio.carta,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Marchio.carta,
      foregroundColor: Marchio.inchiostro,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
          fontFamily: 'Sora',
          fontWeight: FontWeight.w800,
          fontSize: 22,
          color: Marchio.blu),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Marchio.blu.withValues(alpha: 0.12),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Colors.white,
      selectedColor: Marchio.blu,
      side: BorderSide(color: Marchio.blu.withValues(alpha: 0.18)),
      showCheckmark: false,
    ),
  );
}

Color scoreColor(int t) => t >= 75
    ? Marchio.verde
    : t >= 60
        ? Marchio.blu
        : t >= 45
            ? Marchio.ambra
            : Marchio.tenue;

Color licenseColor(LicenseKind k) => switch (k) {
      LicenseKind.libera => Marchio.verde,
      LicenseKind.obblighi => Marchio.blu,
      LicenseKind.daLeggere => Marchio.tenue,
      LicenseKind.ispirazione => Marchio.ambra,
    };

/// 12345 -> "12.345"
String thousands(int n) => n
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
