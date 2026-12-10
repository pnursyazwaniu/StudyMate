import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';

import '../theme/study_mate_theme.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: studyBlue,
      body: Center(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/studymate_logo.png',
                  width: 100,
                  height: 100,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
                const SizedBox(height: 20),
                Text(
                  'StudyMate',
                  style: GoogleFonts.pacifico(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: studyInk,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Plan. Study. Achieve.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: const Color(0xFF243C52),
                  ),
                ),
                const SizedBox(height: 40),
                const CircularProgressIndicator(
                  color: studyInk,
                  semanticsLabel: "Loading StudyMate",
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
