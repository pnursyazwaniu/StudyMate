import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/focus_session.dart';

class FocusSessionService {
  FocusSessionService(this.uid)
    : _sessions = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('focusSessions');

  final String uid;
  final CollectionReference<Map<String, dynamic>> _sessions;

  String newSessionId() => _sessions.doc().id;

  Future<void> saveSession(FocusSession session) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('The signed-in user has changed.');
    }
    await _sessions.doc(session.id).set({
      'minutes': session.minutes,
      'completedAt': Timestamp.fromDate(session.completedAt),
    });
  }

  Stream<List<FocusSession>> watchDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    return _sessions
        .where('completedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('completedAt', isLessThan: Timestamp.fromDate(end))
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            return FocusSession(
              id: doc.id,
              minutes: data['minutes'] as int,
              completedAt: (data['completedAt'] as Timestamp).toDate(),
            );
          }).toList(),
        );
  }
}
