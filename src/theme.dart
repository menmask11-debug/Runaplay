import 'package:flutter/material.dart';

const kRoyal = Color(0xFF7D5512);
const kDeep = Color(0xFF48310A);
const kLilac = Color(0xFFF4DBB0);
const kPink = Color(0xFFE9B965);
const kGold = Color(0xFFFFD15A);
const kDarkGold = Color(0xFFA96A16);

ThemeData runaplayTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: kRoyal,
    brightness: Brightness.dark,
  ).copyWith(primary: kGold, onPrimary: kDeep, secondary: kPink, surface: kDeep);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kDeep,
    appBarTheme: const AppBarTheme(
      backgroundColor: kRoyal,
      foregroundColor: Colors.white,
      centerTitle: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kGold,
        foregroundColor: kDeep,
        elevation: 4,
        shadowColor: kPink,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: kGold,
      foregroundColor: kDeep,
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: kDeep),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: kPink.withOpacity(0.35),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? kGold : kLilac,
            size: s.contains(WidgetState.selected) ? 30 : 24,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: s.contains(WidgetState.selected) ? kGold : kLilac,
          )),
    ),
  );
}
