import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../logic/gpa_calculation.dart';
import '../models/gpa_result.dart';
import '../services/gpa_result_service.dart';

const _blue = Color(0xFF8EBAD8);
const _ink = Color(0xFF304C66);

class GpaCalculatorScreen extends StatefulWidget {
  const GpaCalculatorScreen({
    super.key,
    required this.uid,
    this.initialSemester = 1,
  });

  final int initialSemester;

  final String uid;

  @override
  State<GpaCalculatorScreen> createState() => _GpaCalculatorScreenState();
}

class _GpaCalculatorScreenState extends State<GpaCalculatorScreen> {
  late final _service = GpaResultService(widget.uid);
  late Stream<List<SemesterResult>> _results = _service.watchResults();
  final _drafts = <int, List<GpaCourse>>{};
  late int _semester = widget.initialSemester;
  bool _saving = false;

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save(List<GpaCourse> courses) async {
    if (_saving) return;
    final semester = _semester;
    setState(() => _saving = true);
    try {
      await _service.saveResult(
        SemesterResult(semester: semester, courses: courses),
      );
      if (!mounted) return;
      setState(() => _drafts.remove(semester));
      _message('Semester $semester saved.');
    } catch (_) {
      if (mounted) _message('Unable to save semester. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editCourse(List<GpaCourse> courses, [int? index]) async {
    final course = await showDialog<GpaCourse>(
      context: context,
      builder: (context) => _CourseDialog(
        course: index == null ? null : courses[index],
        existingCodes: {
          for (var i = 0; i < courses.length; i++)
            if (i != index) courses[i].code.toUpperCase(),
        },
      ),
    );
    if (!mounted || course == null) return;
    final updated = [...courses];
    if (index == null) {
      updated.add(course);
    } else {
      updated[index] = course;
    }
    setState(() => _drafts[_semester] = updated);
  }

  Future<void> _reset() async {
    final template = semesterTemplates[_semester] ?? const <GpaCourse>[];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Semester?'),
        content: const Text(
          'This clears the grades and restores the default subjects in this draft. '
          'Your saved result changes only when you save again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      setState(() => _drafts[_semester] = template);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FC),
      appBar: AppBar(
        backgroundColor: _blue,
        title: Text(
          'GPA & CGPA Calculator',
          style: GoogleFonts.quicksand(
            color: _ink,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: StreamBuilder<List<SemesterResult>>(
        key: ObjectKey(_results),
        stream: _results,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to load saved semesters.'),
                  TextButton(
                    onPressed: () =>
                        setState(() => _results = _service.watchResults()),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(
                color: _blue,
                semanticsLabel: 'Loading saved semesters',
              ),
            );
          }
          return _buildCalculator(snapshot.requireData);
        },
      ),
    );
  }

  Widget _buildCalculator(List<SemesterResult> saved) {
    final savedBySemester = {
      for (final result in saved) result.semester: result,
    };
    final courses =
        _drafts[_semester] ??
        savedBySemester[_semester]?.courses ??
        semesterTemplates[_semester] ??
        const <GpaCourse>[];
    final gpa = calculateGpa(courses);
    final cgpa = calculateCgpa(saved);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        DropdownButtonFormField<int>(
          key: ValueKey(_semester),
          initialValue: _semester,
          decoration: const InputDecoration(
            labelText: 'Semester',
            border: OutlineInputBorder(),
          ),
          items: [
            for (var semester = 1; semester <= 7; semester++)
              DropdownMenuItem(
                value: semester,
                child: Text('Semester $semester'),
              ),
          ],
          onChanged: _saving
              ? null
              : (value) => setState(() => _semester = value!),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14);
            final width = constraints.maxWidth < 280 || textScale > 20
                ? constraints.maxWidth
                : (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: width,
                  child: _EstimateCard(label: 'Estimated GPA', totals: gpa),
                ),
                SizedBox(
                  width: width,
                  child: _EstimateCard(label: 'Estimated CGPA', totals: cgpa),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        const Text(
          'CGPA uses saved semesters only. Ungraded subjects and zero-credit subjects are excluded.',
        ),
        const SizedBox(height: 16),
        Text(
          'Subjects',
          style: GoogleFonts.quicksand(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: _ink,
          ),
        ),
        if (courses.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No subjects yet. Add a subject to start.'),
          ),
        for (var index = 0; index < courses.length; index++)
          _CourseTile(
            key: ValueKey(courses[index].code),
            course: courses[index],
            onEdit: _saving ? null : () => _editCourse(courses, index),
            onRemove: _saving
                ? null
                : () => setState(
                    () => _drafts[_semester] = [...courses]..removeAt(index),
                  ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _saving ? null : () => _editCourse(courses),
              icon: const Icon(Icons.add),
              label: const Text('Add Subject'),
            ),
            OutlinedButton(
              onPressed: _saving ? null : _reset,
              child: const Text('Reset'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _ink),
              onPressed:
                  _saving ||
                      (courses.isEmpty &&
                          !savedBySemester.containsKey(_semester))
                  ? null
                  : () => _save(courses),
              child: Text(_saving ? 'Saving…' : 'Save Semester'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Saved Semesters',
          style: GoogleFonts.quicksand(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: _ink,
          ),
        ),
        if (saved.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No saved semesters yet.'),
          ),
        for (final result in saved)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Semester ${result.semester}'),
            subtitle: Text(
              'Estimated GPA ${_format(calculateGpa(result.courses))}',
            ),
            trailing: OutlinedButton(
              onPressed: _saving
                  ? null
                  : () => setState(() => _semester = result.semester),
              child: const Text('Edit'),
            ),
          ),
      ],
    );
  }
}

String _format(GpaTotals totals) => totals.average?.toStringAsFixed(2) ?? '—';

class _EstimateCard extends StatelessWidget {
  const _EstimateCard({required this.label, required this.totals});

  final String label;
  final GpaTotals totals;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _blue,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.quicksand(
              color: _ink,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            _format(totals),
            style: GoogleFonts.poppins(
              color: _ink,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            '${totals.creditedHours} counted credits',
            style: const TextStyle(color: _ink),
          ),
        ],
      ),
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({
    super.key,
    required this.course,
    this.onEdit,
    this.onRemove,
  });

  final GpaCourse course;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        title: Text(course.code, style: GoogleFonts.poppins(color: _ink)),
        subtitle: Text(
          '${course.credits} credits · ${course.grade ?? 'No grade selected'}',
        ),
        onTap: onEdit,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Edit ${course.code}',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Remove ${course.code}',
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseDialog extends StatefulWidget {
  const _CourseDialog({required this.course, required this.existingCodes});

  final GpaCourse? course;
  final Set<String> existingCodes;

  @override
  State<_CourseDialog> createState() => _CourseDialogState();
}

class _CourseDialogState extends State<_CourseDialog> {
  final _form = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.course?.code);
  late final _credits = TextEditingController(
    text: widget.course?.credits.toString(),
  );
  late String? _grade = widget.course?.grade;

  @override
  void dispose() {
    _code.dispose();
    _credits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.course == null ? 'Add Subject' : 'Edit Subject'),
      content: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Subject code'),
                validator: (value) =>
                    validateSubjectCode(value) ??
                    (widget.existingCodes.contains(value!.trim().toUpperCase())
                        ? 'This subject already exists in this semester.'
                        : null),
              ),
              TextFormField(
                controller: _credits,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Credit hours'),
                validator: validateCreditHours,
              ),
              DropdownButtonFormField<String>(
                initialValue: _grade ?? '',
                decoration: const InputDecoration(labelText: 'Grade'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Not selected'),
                  ),
                  for (final grade in gradePoints.keys)
                    DropdownMenuItem(value: grade, child: Text(grade)),
                ],
                onChanged: (value) => _grade = value == '' ? null : value,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(
              context,
              GpaCourse(
                code: _code.text.trim().toUpperCase(),
                credits: int.parse(_credits.text.trim(), radix: 10),
                grade: _grade,
              ),
            );
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
