import 'package:flutter/material.dart';

abstract final class AppTheme {
  static ThemeData get theme => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF80AB)),
    // Remove ink splash effects on GestureDetectors
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
  );

  static const introGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF9C4), Color(0xFFB3E5FC), Color(0xFFF8BBD0)],
  );

  static const screenGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8F5E9), Color(0xFFE3F2FD), Color(0xFFFCE4EC)],
  );
}
