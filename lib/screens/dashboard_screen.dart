import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import '../logic/pomodoro_timer.dart';
import '../logic/reminder_controller.dart';
import '../models/assignment_model.dart';
import '../models/study_profile.dart';
import '../services/assignment_service.dart';
import '../services/focus_session_service.dart';
import '../services/profile_service.dart';
import 'assignment_screens.dart';
import 'focus_timer_screen.dart';
import 'tools_screens.dart';
import 'profile_screens.dart';
import 'reminder_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedIndex = 0;
  PomodoroTimer? _focusTimer;
  FocusSessionService? _focusSessions;
  ReminderController? _reminders;
  late final _user = FirebaseAuth.instance.currentUser!;
  late final _profileService = ProfileService(_user.uid);
  late Stream<StudyProfile?> _profile = _profileService.watchProfile();

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) _reminders = ReminderController(user.uid);
  }

  void _openReminders() {
    final reminders = _reminders;
    if (reminders == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ReminderScreen(controller: reminders),
      ),
    );
  }

  Future<void> _signOut() async {
    try {
      await _reminders?.stop();
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      if (mounted) _reminders?.start();
      rethrow;
    }
  }

  void _openFocusTimer() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final sessions = _focusSessions ??= FocusSessionService(user.uid);
    final timer = _focusTimer ??= PomodoroTimer(
      newSessionId: sessions.newSessionId,
      saveSession: sessions.saveSession,
      onCompleted: (mode) {
        unawaited(SystemSound.play(SystemSoundType.alert));
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${mode.label} complete!')));
      },
    );
    timer.refresh();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            FocusTimerScreen(timer: timer, sessions: sessions),
      ),
    );
  }

  @override
  void dispose() {
    _focusTimer?.dispose();
    _reminders?.dispose();
    super.dispose();
  }

  void changePage(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && selectedIndex != 0) changePage(0);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F9FC),

        appBar: AppBar(
          backgroundColor: const Color(0xFF8EBAD8),
          title: Text(
            'StudyMate',
            style: GoogleFonts.pacifico(
              color: const Color(0xFF304C66),
              fontSize: 26,
            ),
          ),
        ),

        body: StreamBuilder<StudyProfile?>(
          key: ObjectKey(_profile),
          stream: _profile,
          builder: (context, snapshot) {
            final profile = snapshot.data;
            void openGpa([int? semester]) => ToolsScreen.openGpaCalculator(
              context,
              initialSemester: semester ?? profile?.currentSemester,
            );

            return switch (selectedIndex) {
              1 => const AssignmentScreen(),
              2 => ToolsScreen(
                onOpenFocusTimer: _openFocusTimer,
                onOpenGpa: openGpa,
              ),
              3 => ProfileScreen(
                user: _user,
                profile: snapshot,
                onSave: _profileService.save,
                onRetryProfile: () =>
                    setState(() => _profile = _profileService.watchProfile()),
                onOpenGpa: openGpa,
                onSignOut: _signOut,
              ),
              _ => DashboardHome(
                name:
                    profile?.displayName ??
                    (_user.displayName ?? 'Student')
                        .trim()
                        .split(RegExp(r'\s+'))
                        .first,
                onNavigate: changePage,
                onOpenGpa: openGpa,
                onOpenFocusTimer: _openFocusTimer,
                onOpenReminders: _openReminders,
              ),
            };
          },
        ),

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
      ),
    );
  }
}

class DashboardHome extends StatefulWidget {
  const DashboardHome({
    super.key,
    required this.name,
    required this.onNavigate,
    this.watchAssignments,
    this.onOpenGpa,
    this.onOpenFocusTimer,
    this.onOpenReminders,
  });

  final String name;
  final ValueChanged<int> onNavigate;
  final VoidCallback? onOpenGpa;
  final VoidCallback? onOpenFocusTimer;
  final VoidCallback? onOpenReminders;
  final Stream<List<Assignment>> Function()? watchAssignments;

  @override
  State<DashboardHome> createState() => _DashboardHomeState();
}

class _DashboardHomeState extends State<DashboardHome> {
  late Stream<List<Assignment>> _assignments = _watchAssignments();

  Stream<List<Assignment>> _watchAssignments() =>
      widget.watchAssignments?.call() ?? AssignmentService().getAssignments();

  void _retry() {
    setState(() => _assignments = _watchAssignments());
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Assignment>>(
      key: ObjectKey(_assignments),
      stream: _assignments,
      builder: (context, snapshot) => _buildContent(snapshot),
    );
  }

  Widget _buildContent(AsyncSnapshot<List<Assignment>> snapshot) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hello, ${widget.name}! ♡',
            style: GoogleFonts.poppins(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF304C66),
            ),
          ),

          Text(
            "Let's make today productive.",
            style: GoogleFonts.poppins(color: Colors.grey.shade600),
          ),

          const SizedBox(height: 25),

          AssignmentProgressCard(snapshot: snapshot),

          const SizedBox(height: 25),

          Text(
            'Quick Access',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 15),

          LayoutBuilder(
            builder: (context, constraints) {
              final shortcuts = [
                menuCard(
                  'Assignments',
                  Icons.assignment_outlined,
                  const Color(0xFFD6E8F5),
                  () => widget.onNavigate(1),
                ),

                menuCard(
                  'GPA Calculator',
                  Icons.calculate_outlined,
                  const Color(0xFFE7E1F5),
                  widget.onOpenGpa ?? () => widget.onNavigate(2),
                ),

                menuCard(
                  'Focus Timer',
                  Icons.timer_outlined,
                  const Color(0xFFF4E1EB),
                  widget.onOpenFocusTimer ?? () => widget.onNavigate(2),
                ),

                menuCard(
                  'Reminders',
                  Icons.notifications_outlined,
                  const Color(0xFFDFEEE7),
                  widget.onOpenReminders ?? () => widget.onNavigate(1),
                ),
              ];
              if (constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(14) > 16) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: shortcuts,
                );
              }
              return GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: shortcuts,
              );
            },
          ),

          const SizedBox(height: 25),

          _UpcomingDeadlines(
            snapshot: snapshot,
            onViewAll: () => widget.onNavigate(1),
            onRetry: _retry,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 32, color: const Color(0xFF304C66)),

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
}

class AssignmentProgressCard extends StatelessWidget {
  const AssignmentProgressCard({super.key, required this.snapshot});

  final AsyncSnapshot<List<Assignment>> snapshot;

  @override
  Widget build(BuildContext context) {
    final assignments = snapshot.data ?? const <Assignment>[];
    final completed = assignments.where((item) => item.isCompleted).length;
    final ratio = assignments.isEmpty ? 0.0 : completed / assignments.length;
    final waiting = !snapshot.hasData && !snapshot.hasError;
    final status = switch (snapshot) {
      AsyncSnapshot(hasError: true) => 'Unable to load assignment progress',
      _ when waiting => 'Loading assignments…',
      _ => '$completed assignments completed',
    };

    return Container(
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
            style: GoogleFonts.quicksand(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF304C66),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            snapshot.hasData ? '${(ratio * 100).round()}%' : '—',
            style: GoogleFonts.poppins(
              fontSize: 36,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF304C66),
            ),
          ),
          Text(
            status,
            style: GoogleFonts.quicksand(color: const Color(0xFF243C52)),
          ),
          const SizedBox(height: 15),
          LinearProgressIndicator(
            value: waiting ? null : ratio,
            backgroundColor: const Color(0xFFD6E8F5),
            color: Colors.white,
            minHeight: 8,
          ),
        ],
      ),
    );
  }
}

class _UpcomingDeadlines extends StatefulWidget {
  const _UpcomingDeadlines({
    required this.snapshot,
    required this.onViewAll,
    required this.onRetry,
  });

  final AsyncSnapshot<List<Assignment>> snapshot;
  final VoidCallback onViewAll;
  final VoidCallback onRetry;

  @override
  State<_UpcomingDeadlines> createState() => _UpcomingDeadlinesState();
}

class _UpcomingDeadlinesState extends State<_UpcomingDeadlines> {
  late Timer _midnightTimer;

  @override
  void initState() {
    super.initState();
    _scheduleMidnightRefresh();
  }

  void _scheduleMidnightRefresh() {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(midnight.difference(now), () {
      setState(() {});
      _scheduleMidnightRefresh();
    });
  }

  @override
  void dispose() {
    _midnightTimer.cancel();
    super.dispose();
  }

  Widget _buildAssignments(BuildContext context) {
    final snapshot = widget.snapshot;
    if (snapshot.hasError) {
      return Column(
        children: [
          const Text('Unable to load upcoming assignments.'),
          TextButton(onPressed: widget.onRetry, child: const Text('Retry')),
        ],
      );
    }
    if (!snapshot.hasData &&
        snapshot.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: CircularProgressIndicator(
          color: primaryBlue,
          semanticsLabel: 'Loading upcoming deadlines',
        ),
      );
    }

    // AssignmentService delivers snapshots in ascending due-date order.
    final assignments = snapshot.data ?? const <Assignment>[];
    final upcoming = assignments.where((item) => !item.isCompleted).take(3);
    if (upcoming.isEmpty) {
      return const Text('No upcoming assignments yet.');
    }

    final today = DateTime.now();
    return Column(
      children: [
        for (final item in upcoming) _deadlineCard(context, item, today),
      ],
    );
  }

  Widget _deadlineCard(
    BuildContext context,
    Assignment assignment,
    DateTime today,
  ) {
    final due = assignment.dueDate.toLocal();
    // Compare calendar dates so a daylight-saving change cannot shift the label.
    final days = DateTime.utc(
      due.year,
      due.month,
      due.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    final status = switch (days) {
      < 0 => 'Overdue',
      0 => 'Today',
      1 => 'Tomorrow',
      _ => '$days days left',
    };

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: primaryBlue,
          foregroundColor: darkBlue,
          child: Icon(Icons.event_outlined),
        ),
        title: Text(
          assignment.title,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: darkBlue,
          ),
        ),
        subtitle: Text(
          '${assignment.subject}\nDue ${MaterialLocalizations.of(context).formatShortDate(due)}\n$status',
          style: GoogleFonts.quicksand(color: darkBlue),
        ),
        isThreeLine: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Upcoming Deadlines',
              style: GoogleFonts.quicksand(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton(
              onPressed: widget.onViewAll,
              style: TextButton.styleFrom(foregroundColor: darkBlue),
              child: Text(
                'View All',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        Center(child: _buildAssignments(context)),
      ],
    );
  }
}
