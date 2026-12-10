import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../logic/app_lock.dart';
import '../logic/gpa_calculation.dart';
import '../models/gpa_result.dart';
import '../models/study_profile.dart';
import '../services/gpa_result_service.dart';

const _blue = Color(0xFF8EBAD8);
const _ink = Color(0xFF304C66);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.profile,
    required this.onSave,
    required this.onRetryProfile,
    required this.onOpenGpa,
    required this.onSignOut,
  });

  final User user;
  final AsyncSnapshot<StudyProfile?> profile;
  final Future<void> Function(StudyProfile) onSave;
  final VoidCallback onRetryProfile;
  final void Function(int?) onOpenGpa;
  final Future<void> Function() onSignOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _gpaService = GpaResultService(widget.user.uid);
  late var _results = _gpaService.watchResults();
  final _appLock = AppLock();
  bool? _enabled;
  bool _lockError = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadLock();
  }

  Future<void> _loadLock() async {
    try {
      final enabled = await _appLock.isEnabled(widget.user.uid);
      if (mounted) {
        setState(() {
          _enabled = enabled;
          _lockError = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _lockError = true);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleLock(bool enabled) async {
    setState(() => _busy = true);
    final error = await _appLock.setEnabled(widget.user.uid, enabled);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (error == null) _enabled = enabled;
    });
    _message(error ?? (enabled ? 'App Lock enabled.' : 'App Lock disabled.'));
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await widget.onSignOut();
    } catch (_) {
      if (mounted) _message('Unable to sign out. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile.data;
    final name = profile?.displayName ?? widget.user.displayName ?? 'Student';
    final email = widget.user.email ?? '';
    final photo = widget.user.photoURL;
    final semester = profile?.currentSemester;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: ClipOval(
            child: SizedBox.square(
              dimension: 100,
              child: photo == null || photo.isEmpty
                  ? const _DefaultAvatar()
                  : Image.network(
                      photo,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const _DefaultAvatar(),
                      frameBuilder: (_, child, frame, sync) =>
                          sync || frame != null
                          ? child
                          : const _DefaultAvatar(),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          name,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: _ink,
          ),
        ),
        Text(email, textAlign: TextAlign.center),
        if (widget.profile.hasError)
          Center(
            child: TextButton(
              onPressed: widget.onRetryProfile,
              child: const Text('Unable to load profile · Retry'),
            ),
          )
        else if (widget.profile.connectionState == ConnectionState.waiting)
          const LinearProgressIndicator(color: _blue)
        else
          Center(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit Profile'),
              onPressed: () async {
                final saved = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) => _EditProfileDialog(
                    name: name,
                    email: email,
                    semester: semester,
                    onSave: widget.onSave,
                  ),
                );
                if (mounted && saved == true) _message('Profile updated.');
              },
            ),
          ),
        const SizedBox(height: 16),
        _ProfileSection(
          title: 'Academic Profile',
          subtitle: Text('Current Semester: ${semester ?? 'Not selected'}'),
          child: StreamBuilder<List<SemesterResult>>(
            key: ObjectKey(_results),
            stream: _results,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Unable to load semester results.'),
                    TextButton(
                      onPressed: () =>
                          setState(() => _results = _gpaService.watchResults()),
                      child: const Text('Retry Results'),
                    ),
                  ],
                );
              }
              if (!snapshot.hasData) {
                return const LinearProgressIndicator(color: _blue);
              }
              final results = snapshot.requireData.reversed.toList();
              final latest = results.isEmpty ? null : results.first;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Latest GPA: ${latest == null ? '—' : _estimate(calculateGpa(latest.courses))}',
                  ),
                  Text('Estimated CGPA: ${_estimate(calculateCgpa(results))}'),
                  const Divider(),
                  Text(
                    'Past Semester Results',
                    style: GoogleFonts.quicksand(
                      color: _ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (results.isEmpty)
                    const Text('No saved semester results yet.'),
                  for (final result in results)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Semester ${result.semester}'),
                      subtitle: Text(
                        'Estimated GPA ${_estimate(calculateGpa(result.courses))}',
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => widget.onOpenGpa(result.semester),
                    ),
                  TextButton.icon(
                    onPressed: () => widget.onOpenGpa(semester),
                    icon: const Icon(Icons.calculate_outlined),
                    label: Text(
                      results.isEmpty
                          ? 'Add Semester Result'
                          : 'Open GPA Calculator',
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        _ProfileSection(
          title: 'Security Settings',
          child: !AppLock.supported
              ? const Text(
                  'App Lock is available on supported Android devices.',
                )
              : _lockError
              ? TextButton(
                  onPressed: _loadLock,
                  child: const Text('Unable to load App Lock · Retry'),
                )
              : _enabled == null
              ? const LinearProgressIndicator(color: _blue)
              : SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('App Lock'),
                  subtitle: const Text(
                    'Require fingerprint or device PIN when opening StudyMate.',
                  ),
                  value: _enabled!,
                  activeThumbColor: _ink,
                  activeTrackColor: _blue,
                  onChanged: _busy ? null : _toggleLock,
                ),
        ),
        const SizedBox(height: 12),
        Center(
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
          ),
        ),
      ],
    );
  }
}

String _estimate(GpaTotals totals) => totals.average?.toStringAsFixed(2) ?? '—';

class _DefaultAvatar extends StatelessWidget {
  const _DefaultAvatar();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: _blue,
    child: Icon(Icons.person, size: 50, color: _ink),
  );
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final Widget child;
  final Widget? subtitle;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: GoogleFonts.quicksand(
              color: _ink,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ?subtitle,
          child,
        ],
      ),
    ),
  );
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({
    required this.name,
    required this.email,
    required this.semester,
    required this.onSave,
  });

  final String name;
  final String email;
  final int? semester;
  final Future<void> Function(StudyProfile) onSave;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  late var _semester = widget.semester;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        StudyProfile(
          displayName: _name.text.trim(),
          currentSemester: _semester!,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to save profile. Please try again.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('Edit Profile'),
      content: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'StudyMate display name',
                ),
                validator: StudyProfile.validateName,
              ),
              TextFormField(
                initialValue: widget.email,
                readOnly: true,
                decoration: const InputDecoration(labelText: 'Google email'),
              ),
              DropdownButtonFormField<int>(
                initialValue: _semester,
                decoration: const InputDecoration(
                  labelText: 'Current Semester',
                ),
                items: [
                  for (var i = 1; i <= 7; i++)
                    DropdownMenuItem(value: i, child: Text('Semester $i')),
                ],
                onChanged: _saving ? null : (value) => _semester = value,
                validator: (value) => StudyProfile.isValidSemester(value)
                    ? null
                    : 'Choose a semester.',
              ),
              if (_error != null) Text(_error!),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save Changes'),
        ),
      ],
    ),
  );
}
