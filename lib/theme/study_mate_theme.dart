import 'package:flutter/material.dart';

const studyBlue = Color(0xFF8EBAD8);
const studyInk = Color(0xFF304C66);
const studyBackground = Color(0xFFF5F9FC);

ThemeData buildStudyMateTheme() => ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: studyBackground,
  colorScheme: ColorScheme.fromSeed(
    seedColor: studyBlue,
    primary: studyInk,
    onPrimary: Colors.white,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: studyBlue,
    foregroundColor: studyInk,
  ),
  cardTheme: CardThemeData(
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
  ),
  dialogTheme: DialogThemeData(
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
  ),
);
