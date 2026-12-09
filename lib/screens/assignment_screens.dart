

import 'package:flutter/material.dart';
import '../models/assignment_model.dart';
import '../services/assignment_service.dart';
import '../services/subject_service.dart';

const primaryBlue = Color(0xFF8EBAD8);
const darkBlue = Color(0xFF304C66);
const pageBackground = Color(0xFFF5F9FC);

class AssignmentScreen extends StatefulWidget {
  const AssignmentScreen({super.key});

  @override
  State<AssignmentScreen> createState() =>
      _AssignmentScreenState();
}

class _AssignmentScreenState extends State<AssignmentScreen> {
  final AssignmentService _service = AssignmentService();

  late Stream<List<Assignment>> _stream;

  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _stream = _service.getAssignments();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> openForm({Assignment? assignment}) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AssignmentForm(
        assignment: assignment,
        service: _service,
      ),
    );

    if (saved == true) {
      showMessage(
        assignment == null
            ? 'Assignment added successfully.'
            : 'Assignment updated successfully.',
      );
    }
  }

  Future<void> deleteAssignment(
    Assignment assignment,
  ) async {
    if (_busyIds.contains(assignment.id)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Assignment'),
        content: Text(
          'Are you sure you want to delete "${assignment.title}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyIds.add(assignment.id));

    try {
      await _service.deleteAssignment(assignment.id);
      showMessage('Assignment deleted successfully.');
    } catch (e) {
      showMessage('Unable to delete. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _busyIds.remove(assignment.id));
      }
    }
  }

  Future<void> toggleCompleted(
    Assignment assignment,
    bool value,
  ) async {
    if (_busyIds.contains(assignment.id)) return;

    setState(() => _busyIds.add(assignment.id));

    try {
      await _service.toggleCompleted(
        assignment.id,
        value,
      );

      showMessage(
        value
            ? 'Assignment completed!'
            : 'Assignment marked as pending.',
      );
    } catch (e) {
      showMessage('Unable to update. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _busyIds.remove(assignment.id));
      }
    }
  }

  Color priorityColor(String priority) {
    switch (priority) {
      case 'High':
        return Colors.red.shade700;
      case 'Medium':
        return Colors.orange.shade800;
      default:
        return Colors.green.shade700;
    }
  }

  Widget assignmentCard(Assignment assignment) {
    final color = priorityColor(assignment.priority);
    final today = DateUtils.dateOnly(DateTime.now());

    final overdue = !assignment.isCompleted &&
        DateUtils.dateOnly(assignment.dueDate)
            .isBefore(today);

    final busy = _busyIds.contains(assignment.id);

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              activeColor: darkBlue,
              value: assignment.isCompleted,
              onChanged: busy
                  ? null
                  : (value) {
                      if (value != null) {
                        toggleCompleted(assignment, value);
                      }
                    },
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assignment.title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: darkBlue,
                        decoration: assignment.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      assignment.subject,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        color: darkBlue,
                      ),
                    ),
                    if (SubjectService.defaultSubjects
                        .containsKey(assignment.subject))
                      Text(
                        SubjectService.defaultSubjects[
                            assignment.subject]!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    if (assignment.description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(assignment.description),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                          color: darkBlue,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          formatDate(assignment.dueDate),
                          style: TextStyle(
                            color: overdue
                                ? Colors.red.shade700
                                : darkBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: color.withAlpha(25),
                            borderRadius:
                                BorderRadius.circular(20),
                          ),
                          child: Text(
                            assignment.priority,
                            style: TextStyle(color: color),
                          ),
                        ),
                        if (overdue)
                          Text(
                            'Overdue',
                            style: TextStyle(
                              color: Colors.red.shade700,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        if (assignment.isCompleted)
                          const Text(
                            'Completed',
                            style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            PopupMenuButton<String>(
              enabled: !busy,
              onSelected: (value) {
                if (value == 'edit') {
                  openForm(assignment: assignment);
                } else if (value == 'delete') {
                  deleteAssignment(assignment);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Text('Edit'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'My Assignments',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: darkBlue,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Organise your tasks and deadlines.',
              ),
              const SizedBox(height: 20),
              Expanded(
                child: StreamBuilder<List<Assignment>>(
                  stream: _stream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 48,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Unable to load assignments.',
                            ),
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _stream =
                                      _service.getAssignments();
                                });
                              },
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      );
                    }

                    if (snapshot.connectionState ==
                            ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    final assignments = snapshot.data ?? [];

                    if (assignments.isEmpty) {
                      return const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.assignment_outlined,
                              size: 80,
                              color: primaryBlue,
                            ),
                            SizedBox(height: 15),
                            Text(
                              'No assignments yet',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: darkBlue,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text('Add your first assignment!'),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: assignments.length,
                      itemBuilder: (context, index) {
                        return assignmentCard(
                          assignments[index],
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: darkBlue,
                    padding: const EdgeInsets.all(16),
                  ),
                  onPressed: () => openForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Assignment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Reusable form for adding and editing assignments.

class AssignmentForm extends StatefulWidget {
  final Assignment? assignment;
  final AssignmentService service;

  const AssignmentForm({
    super.key,
    this.assignment,
    required this.service,
  });

  @override
  State<AssignmentForm> createState() =>
      _AssignmentFormState();
}

class _AssignmentFormState extends State<AssignmentForm> {
  final _formKey = GlobalKey<FormState>();
  final SubjectService _subjectService = SubjectService();

  late TextEditingController _titleController;
  late TextEditingController _descriptionController;

  final _customSubjectController = TextEditingController();

  late Stream<List<String>> _subjectStream;

  late DateTime dueDate;
  late String priority;

  String? selectedSubject;
  String? errorMessage;
  String? subjectError;

  bool isSaving = false;
  bool isAddingSubject = false;
  bool showCustomSubject = false;

  bool get isBusy => isSaving || isAddingSubject;

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(
      text: widget.assignment?.title ?? '',
    );

    _descriptionController = TextEditingController(
      text: widget.assignment?.description ?? '',
    );

    selectedSubject = widget.assignment?.subject;

    dueDate =
        widget.assignment?.dueDate ?? DateTime.now();

    priority = widget.assignment?.priority ?? 'Medium';

    _subjectStream = _subjectService.getSubjects();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _customSubjectController.dispose();
    super.dispose();
  }

  Future<void> addCustomSubject() async {
    if (isBusy) return;

    final code = _customSubjectController.text
        .trim()
        .toUpperCase();

    if (code.isEmpty) {
      setState(() {
        subjectError = 'Please enter a subject code.';
      });
      return;
    }

    if (!RegExp(r'^[A-Z0-9]{2,15}$').hasMatch(code)) {
      setState(() {
        subjectError = 'Enter a valid code, e.g. ISP530.';
      });
      return;
    }

    setState(() {
      isAddingSubject = true;
      subjectError = null;
    });

    try {
      await _subjectService.addSubject(code);

      if (!mounted) return;

      setState(() {
        selectedSubject = code;
        showCustomSubject = false;
        _customSubjectController.clear();
      });
    } on ArgumentError catch (e) {
      if (!mounted) return;

      setState(() {
        subjectError = e.message.toString();
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        subjectError =
            'Unable to add subject. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => isAddingSubject = false);
      }
    }
  }

  Widget subjectDropdown() {
    return StreamBuilder<List<String>>(
      stream: _subjectStream,
      builder: (context, snapshot) {
        final subjects = <String>{
          ...SubjectService.defaultSubjects.keys,
          ...?snapshot.data,
          ?selectedSubject,
        }.toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey(
                showCustomSubject
                    ? 'other'
                    : selectedSubject,
              ),
              initialValue: showCustomSubject
                  ? '__other__'
                  : selectedSubject,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Subject',
                border: OutlineInputBorder(),
              ),
              hint: const Text('Select Subject'),
              items: [
                ...subjects.map(
                  (subject) => DropdownMenuItem(
                    value: subject,
                    child: Text(subject),
                  ),
                ),
                const DropdownMenuItem(
                  value: '__other__',
                  child: Text('+ Add Other Subject'),
                ),
              ],
              onChanged: isBusy
                  ? null
                  : (value) {
                      setState(() {
                        subjectError = null;

                        if (value == '__other__') {
                          showCustomSubject = true;
                          selectedSubject = null;
                        } else {
                          selectedSubject = value;
                          showCustomSubject = false;
                        }
                      });
                    },
              validator: (value) {
                if (selectedSubject == null ||
                    showCustomSubject) {
                  return 'Please select or add a subject.';
                }
                return null;
              },
            ),
            if (snapshot.connectionState ==
                    ConnectionState.waiting &&
                !snapshot.hasData)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
            if (snapshot.hasError)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Unable to load custom subjects.',
                    ),
                  ),
                  TextButton(
                    onPressed: isBusy
                        ? null
                        : () {
                            setState(() {
                              _subjectStream =
                                  _subjectService.getSubjects();
                            });
                          },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            if (selectedSubject != null &&
                SubjectService.defaultSubjects
                    .containsKey(selectedSubject))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  SubjectService.defaultSubjects[
                      selectedSubject]!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: darkBlue,
                  ),
                ),
              ),
            if (showCustomSubject) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _customSubjectController,
                enabled: !isBusy,
                maxLength: 15,
                textCapitalization:
                    TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'New Subject Code',
                  hintText: 'e.g. ISP530',
                  border: const OutlineInputBorder(),
                  errorText: subjectError,
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isBusy
                      ? null
                      : addCustomSubject,
                  icon: isAddingSubject
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.add),
                  label: Text(
                    isAddingSubject
                        ? 'Adding...'
                        : 'Add Subject',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: darkBlue,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: dueDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected != null && mounted) {
      setState(() => dueDate = selected);
    }
  }

  Future<void> saveAssignment() async {
    if (isBusy) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      isSaving = true;
      errorMessage = null;
    });

    final assignment = Assignment(
      id: widget.assignment?.id ?? '',
      title: _titleController.text.trim(),
      subject: selectedSubject!,
      description: _descriptionController.text.trim(),
      dueDate: DateUtils.dateOnly(dueDate),
      priority: priority,
      isCompleted:
          widget.assignment?.isCompleted ?? false,
    );

    try {
      if (widget.assignment == null) {
        await widget.service.addAssignment(assignment);
      } else {
        await widget.service.updateAssignment(assignment);
      }

      if (!mounted) return;

      setState(() => isSaving = false);

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
        errorMessage =
            'Unable to save assignment. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !isBusy,
      child: AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: Text(
          widget.assignment == null
              ? 'Add Assignment'
              : 'Edit Assignment',
          style: const TextStyle(
            color: darkBlue,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _titleController,
                    enabled: !isBusy,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Assignment Title',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.trim().isEmpty) {
                        return 'Please enter a title.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Subject dropdown
                  subjectDropdown(),

                  const SizedBox(height: 15),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.calendar_today_outlined,
                      color: darkBlue,
                    ),
                    title: const Text('Due Date'),
                    subtitle: Text(
                      '${dueDate.day}/${dueDate.month}/${dueDate.year}',
                    ),
                    trailing: const Icon(
                      Icons.arrow_drop_down,
                    ),
                    onTap: isBusy ? null : selectDate,
                  ),
                  const SizedBox(height: 12),

                  DropdownButtonFormField<String>(
                    initialValue: priority,
                    decoration: const InputDecoration(
                      labelText: 'Priority',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Low', 'Medium', 'High']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: isBusy
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => priority = value);
                            }
                          },
                  ),
                  const SizedBox(height: 15),

                  TextFormField(
                    controller: _descriptionController,
                    enabled: !isBusy,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      labelText: 'Description (Optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: Colors.red,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: isBusy
                ? null
                : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: isBusy || showCustomSubject
                ? null
                : saveAssignment,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryBlue,
              foregroundColor: darkBlue,
            ),
            child: isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Text('Save Assignment'),
          ),
        ],
      ),
    );
  }
}
