
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SubjectService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const Map<String, String> defaultSubjects = {
    'CSC661': 'Advanced Mobile Application Development',
    'CSP600': 'Project Formulation',
    'ENT600': 'Technology Entrepreneurship',
    'HRM533': 'Introduction to Human Resource Management',
    'ISP642': 'Business Intelligence',
    'TMC501': 'Introductory Mandarin (Level III)',
    'CSC579': 'Mobile Computing Security',
    'CSC584': 'Enterprise Programming',
    'CSP650': 'Project',
    'EET699': 'English Exit Test',
    'ICT652': 'Ethical, Social, and Professional Issues in ICT',
    'ITT569': 'Internet of Things (IoT)',
    'CST688': 'Computing Science Industrial Training',
  };

  CollectionReference<Map<String, dynamic>>
      get _subjects {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('User is not logged in.');
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('subjects');
  }

  // Get default and custom subjects.
  Stream<List<String>> getSubjects() {
    return _subjects.snapshots().map((snapshot) {
      final customSubjects = snapshot.docs
          .map((doc) => doc.id)
          .toList();

      return {
        ...defaultSubjects.keys,
        ...customSubjects,
      }.toList();
    });
  }

  // Add a new custom subject.
  Future<void> addSubject(String subject) async {
    final code = subject.trim().toUpperCase();

    if (code.isEmpty) {
      throw ArgumentError('Please enter a subject code.');
    }

    if (!RegExp(r'^[A-Z0-9]{2,15}$').hasMatch(code)) {
      throw ArgumentError('Please enter a valid subject code.');
    }

    if (defaultSubjects.containsKey(code)) {
      throw ArgumentError('Subject already exists.');
    }

    await _firestore.runTransaction((transaction) async {
      final reference = _subjects.doc(code);
      final existing = await transaction.get(reference);

      if (existing.exists) {
        throw ArgumentError('Subject already exists.');
      }

      transaction.set(reference, {
        'code': code,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
