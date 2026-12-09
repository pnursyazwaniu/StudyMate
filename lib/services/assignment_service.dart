import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/assignment_model.dart';

import '../models/assignment_reminder.dart';

class AssignmentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _assignments {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('User is not logged in.');
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('assignments');
  }

  // CREATE
  Future<void> addAssignment(Assignment assignment) async {
    await _assignments.add(assignment.toMap());
  }

  // READ
  Stream<List<Assignment>> getAssignments() {
    return _assignments
        .orderBy('dueDate')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Assignment.fromFirestore(doc))
              .toList(),
        );
  }

  Stream<({List<Assignment> assignments, bool fromCache})> watchReminders() =>
      _assignments
          .orderBy('dueDate')
          .snapshots(includeMetadataChanges: true)
          .map(
            (snapshot) => (
              assignments: snapshot.docs.map(Assignment.fromFirestore).toList(),
              fromCache: snapshot.metadata.isFromCache,
            ),
          );

  Future<void> setReminder(String id, AssignmentReminder? reminder) =>
      _assignments.doc(id).update({
        'reminder': reminder?.toFirestore() ?? FieldValue.delete(),
      });

  // UPDATE
  Future<void> updateAssignment(Assignment assignment) async {
    await _assignments.doc(assignment.id).update(assignment.toMap());
  }

  // UPDATE COMPLETION STATUS
  Future<void> toggleCompleted(String id, bool isCompleted) async {
    await _assignments.doc(id).update({'isCompleted': isCompleted});
  }

  // DELETE
  Future<void> deleteAssignment(String id) async {
    await _assignments.doc(id).delete();
  }

  // CALCULATE PROGRESS
  double calculateProgress(List<Assignment> assignments) {
    if (assignments.isEmpty) return 0;

    final completed = assignments
        .where((assignment) => assignment.isCompleted)
        .length;

    return (completed / assignments.length) * 100;
  }
}
