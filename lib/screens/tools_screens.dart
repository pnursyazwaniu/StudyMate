import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'gpa_calculator_screen.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({
    super.key,
    required this.onOpenFocusTimer,
    this.onOpenGpa,
  });

  final VoidCallback? onOpenGpa;

  final VoidCallback onOpenFocusTimer;

  static void openGpaCalculator(BuildContext context, {int? initialSemester}) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => GpaCalculatorScreen(
          uid: user.uid,
          initialSemester: initialSemester ?? 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Study Tools',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF304C66),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: const Color(0xFFD6E8F5),
          elevation: 0,
          child: ListTile(
            leading: const Icon(
              Icons.calculate_outlined,
              color: Color(0xFF304C66),
            ),
            title: Text(
              'GPA Calculator',
              style: GoogleFonts.poppins(color: const Color(0xFF304C66)),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenGpa ?? () => openGpaCalculator(context),
          ),
        ),
        Card(
          color: const Color(0xFFD6E8F5),
          elevation: 0,
          child: ListTile(
            leading: const Icon(Icons.timer_outlined, color: Color(0xFF304C66)),
            title: Text(
              'Focus Timer',
              style: GoogleFonts.poppins(color: const Color(0xFF304C66)),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenFocusTimer,
          ),
        ),
      ],
    );
  }
}
