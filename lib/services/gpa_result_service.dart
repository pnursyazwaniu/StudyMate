import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/gpa_result.dart';

class GpaResultService {
  GpaResultService(String uid)
    : _results = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('semesterResults');

  final CollectionReference<Map<String, dynamic>> _results;

  Stream<List<SemesterResult>> watchResults() => _results
      .orderBy('semester')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((document) => SemesterResult.fromMap(document.data()))
            .toList(),
      );

  Future<void> saveResult(SemesterResult result) async {
    if (FirebaseAuth.instance.currentUser?.uid != _results.parent?.id) {
      throw StateError('The signed-in user has changed.');
    }
    await _results.doc(result.semester.toString()).set(result.toMap());
  }
}
