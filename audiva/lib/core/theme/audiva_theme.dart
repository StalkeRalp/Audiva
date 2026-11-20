import 'package:flutter/material.dart';

class AudivaPalette {
  const AudivaPalette({required this.apple});
  final bool apple;
  Color get background =>
      apple ? const Color(0xfff3f5f7) : const Color(0xff060b18);
  Color get surface => apple ? Colors.white : const Color(0xff101a2d);
  Color get raised => apple ? const Color(0xffe9edf2) : const Color(0xff14223a);
  Color get accent => apple ? const Color(0xff168a8e) : const Color(0xff76eee9);
  Color get secondary =>
      apple ? const Color(0xff7864c8) : const Color(0xff8c7cff);
  Color get text => apple ? const Color(0xff171e29) : const Color(0xffeff4ff);
  Color get muted => apple ? const Color(0xff687486) : const Color(0xffaebbd7);
  Color get border =>
      apple ? const Color(0xffdde3ea) : Colors.white.withValues(alpha: .09);

  ThemeData toTheme() => ThemeData(
    useMaterial3: true,
    brightness: apple ? Brightness.light : Brightness.dark,
    fontFamily: 'Geologica',
    scaffoldBackgroundColor: background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: accent,
      brightness: apple ? Brightness.light : Brightness.dark,
      surface: surface,
      primary: accent,
      secondary: secondary,
    ),
    textTheme: ThemeData(
      brightness: apple ? Brightness.light : Brightness.dark,
      fontFamily: 'Geologica',
    ).textTheme.apply(bodyColor: text, displayColor: text),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      hintStyle: TextStyle(color: muted),
      prefixIconColor: muted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: accent, width: 1.4),
      ),
    ),
  );
}
