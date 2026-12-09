import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/logic/gpa_calculation.dart';
import 'package:studymate/models/gpa_result.dart';

void main() {
  test('GPA uses the weighted UiTM points for each graded credit', () {
    final result = calculateGpa(const [
      GpaCourse(code: 'CSC661', credits: 3, grade: 'A-'),
      GpaCourse(code: 'TMC501', credits: 2, grade: 'B+'),
      GpaCourse(code: 'UNGRADED', credits: 4),
    ]);
    expect(result.creditedHours, 5);
    expect(result.weightedHundredths, 1767);
    expect(result.average, closeTo(3.534, 1e-9));
  });

  test('CGPA weights every saved semester by its graded credits', () {
    final results = [
      SemesterResult(
        semester: 1,
        courses: const [GpaCourse(code: 'AAA', credits: 3, grade: 'A')],
      ),
      SemesterResult(
        semester: 2,
        courses: const [
          GpaCourse(code: 'BBB', credits: 9, grade: 'C'),
          GpaCourse(code: 'CCC', credits: 3),
        ],
      ),
    ];
    final result = calculateCgpa(results);
    expect(result.creditedHours, 12);
    expect(result.average, 2.5);
    expect(calculateCgpa([]).average, isNull);
  });

  test('zero credits and ungraded subjects leave an undefined GPA', () {
    final result = calculateGpa(const [
      GpaCourse(code: 'EET699', credits: 0, grade: 'A+'),
      GpaCourse(code: 'TMC501', credits: 2),
    ]);
    expect(result.creditedHours, 0);
    expect(result.weightedHundredths, 0);
    expect(result.average, isNull);
  });

  test('F contributes counted credits with zero grade points', () {
    final result = calculateGpa(const [
      GpaCourse(code: 'FAILED', credits: 3, grade: 'F'),
      GpaCourse(code: 'EET699', credits: 0, grade: 'A'),
    ]);
    expect(result.creditedHours, 3);
    expect(result.average, 0);
  });

  test('reject invalid subject and credit input and accept zero credits', () {
    expect(validateSubjectCode('  '), isNotNull);
    expect(validateSubjectCode(' CSC661 '), isNull);
    for (final invalid in [null, '', '-1', '2.5', 'abc', '0x10']) {
      expect(
        validateCreditHours(invalid),
        isNotNull,
        reason: 'value: $invalid',
      );
    }
    for (final valid in ['0', ' 3 ', '7']) {
      expect(validateCreditHours(valid), isNull);
    }
  });

  test('the semester templates match the requested courses and credits', () {
    Map<String, int> creditsFor(int semester) => {
      for (final course in semesterTemplates[semester]!)
        course.code: course.credits,
    };
    expect(semesterTemplates.keys, [5, 6, 7]);
    expect(creditsFor(5), {
      'CSC661': 3,
      'CSP600': 3,
      'ENT600': 3,
      'HRM533': 3,
      'ISP642': 3,
      'TMC501': 2,
    });
    expect(creditsFor(6), {
      'CSC579': 3,
      'CSC584': 3,
      'CSP650': 6,
      'EET699': 0,
      'ICT652': 3,
      'ITT569': 3,
    });
    expect(creditsFor(7), {'CST688': 7});
  });

  test(
    'Firestore payload preserves grade, including null, and zero credits',
    () {
      final original = SemesterResult(
        semester: 6,
        courses: const [
          GpaCourse(code: 'EET699', credits: 0, grade: 'A'),
          GpaCourse(code: 'CSC584', credits: 3),
        ],
      );
      final restored = SemesterResult.fromMap(original.toMap());
      expect(restored.toMap(), original.toMap());
      expect(restored.courses.last.grade, isNull);
    },
  );

  test('the UiTM grade scale includes every required grade', () {
    expect(gradePoints, {
      'A+': 400,
      'A': 400,
      'A-': 367,
      'B+': 333,
      'B': 300,
      'B-': 267,
      'C+': 233,
      'C': 200,
      'C-': 167,
      'D+': 133,
      'D': 100,
      'E': 67,
      'F': 0,
    });
  });
}
