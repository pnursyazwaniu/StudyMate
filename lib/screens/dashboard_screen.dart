import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import 'assignment_screens.dart';
import 'tools_screens.dart';
import 'profile_screens.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() =>
      _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedIndex = 0;

  void changePage(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  Widget buildHome() {
    final user = FirebaseAuth.instance.currentUser;

    final name =
        user?.displayName?.split(' ').first ?? 'Student';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hello, $name! ♡',
            style: GoogleFonts.poppins(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF304C66),
            ),
          ),

          Text(
            "Let's make today productive.",
            style: GoogleFonts.poppins(
              color: Colors.grey.shade600,
            ),
          ),

          const SizedBox(height: 25),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF8EBAD8),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Assignment Progress',
                  style:GoogleFonts.quicksand(
                    fontSize: 18,
                     fontWeight: FontWeight.w700,
                    color: const Color(0xFF304C66),
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  '0%',
                  style: GoogleFonts.poppins(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF304C66),
                  ),
                ),

                 Text(
                  '0 assignments completed',
                  style:  GoogleFonts.quicksand(
                    color: Color(0xFF304C66),
                  ),
                ),

                const SizedBox(height: 15),

                const LinearProgressIndicator(
                  value: 0,
                  backgroundColor: Color(0xFFD6E8F5),
                  color: Colors.white,
                  minHeight: 8,
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          Text(
            'Quick Access',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.35,
            children: [
              menuCard(
                'Assignments',
                Icons.assignment_outlined,
                const Color(0xFFD6E8F5),
                () => changePage(1),
              ),

              menuCard(
                'GPA Calculator',
                Icons.calculate_outlined,
                const Color(0xFFE7E1F5),
                () => changePage(2),
              ),

              menuCard(
                'Focus Timer',
                Icons.timer_outlined,
                const Color(0xFFF4E1EB),
                () => changePage(2),
              ),

              menuCard(
                'Reminders',
                Icons.notifications_outlined,
                const Color(0xFFDFEEE7),
                () => changePage(1),
              ),
            ],
          ),

          const SizedBox(height: 25),

          Text(
            'Upcoming Deadlines',
            style: GoogleFonts.quicksand(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          const Center(
            child: Text('No upcoming assignments yet.'),
          ),
        ],
      ),
    );
  }

  Widget menuCard(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Card(
      color: color,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 32,
                color: const Color(0xFF304C66),
              ),

              const SizedBox(height: 8),

              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF304C66),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      buildHome(),
      const AssignmentScreen(),
      const ToolsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FC),

      appBar: AppBar(
        backgroundColor: const Color(0xFF8EBAD8),
        title: Text(
          'StudyMate',
          style: GoogleFonts.pacifico(
            color: Colors.white,
            fontSize: 26,
          ),
        ),
      ),

      body: pages[selectedIndex],

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        onTap: changePage,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF304C66),
        unselectedItemColor: Colors.grey,
        backgroundColor: Colors.white,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            label: 'Tasks',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calculate_outlined),
            label: 'Tools',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}