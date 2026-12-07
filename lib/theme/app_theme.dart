import 'package:flutter/material.dart';

const navy = Color(0xFF101746);
const blue = Color(0xFF233A9B);
const yellow = Color(0xFFFFD51E);
const pale = Color(0xFFF5F6FB);

ThemeData buildWonderlaTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: pale,
    colorScheme: ColorScheme.fromSeed(
      seedColor: blue,
      primary: blue,
      surface: Colors.white,
    ),
    fontFamily: 'Roboto',
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: pale,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: navy.withValues(alpha: .08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: blue, width: 1.5),
      ),
    ),
  );
}
