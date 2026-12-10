import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/study_profile.dart';

class ProfileService {
  ProfileService(this.uid)
    : _profile = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('profile')
          .doc('info');

  final String uid;
  final DocumentReference<Map<String, dynamic>> _profile;

  Stream<StudyProfile?> watchProfile() => _profile.snapshots().map(
    (snapshot) => StudyProfile.fromMap(snapshot.data()),
  );

  Future<void> save(StudyProfile profile) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('The signed-in user has changed.');
    }
    if (StudyProfile.validateName(profile.displayName) != null ||
        !StudyProfile.isValidSemester(profile.currentSemester)) {
      throw ArgumentError('Invalid profile.');
    }
    await _profile.set(profile.toMap());
  }
}
