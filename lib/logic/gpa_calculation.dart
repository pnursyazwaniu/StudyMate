import '../models/gpa_result.dart';

// Grade points are stored in hundredths to keep weighted totals exact.
const gradePoints = <String, int>{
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
};

const semesterTemplates = <int, List<GpaCourse>>{
  5: [
    GpaCourse(code: 'CSC661', credits: 3),
    GpaCourse(code: 'CSP600', credits: 3),
    GpaCourse(code: 'ENT600', credits: 3),
    GpaCourse(code: 'HRM533', credits: 3),
    GpaCourse(code: 'ISP642', credits: 3),
    GpaCourse(code: 'TMC501', credits: 2),
  ],
  6: [
    GpaCourse(code: 'CSC579', credits: 3),
    GpaCourse(code: 'CSC584', credits: 3),
    GpaCourse(code: 'CSP650', credits: 6),
    GpaCourse(code: 'EET699', credits: 0),
    GpaCourse(code: 'ICT652', credits: 3),
    GpaCourse(code: 'ITT569', credits: 3),
  ],
  7: [GpaCourse(code: 'CST688', credits: 7)],
};

String? validateSubjectCode(String? value) {
  final code = value?.trim() ?? '';
  return code.isEmpty ? 'Enter a subject code.' : null;
}

String? validateCreditHours(String? value) {
  final credits = int.tryParse(value?.trim() ?? '', radix: 10);
  return credits == null || credits < 0
      ? 'Enter a whole number of 0 or more.'
      : null;
}

class GpaTotals {
  const GpaTotals(this.creditedHours, this.weightedHundredths);

  final int creditedHours;
  final int weightedHundredths;

  double? get average =>
      creditedHours == 0 ? null : weightedHundredths / (100 * creditedHours);
}

GpaTotals calculateGpa(Iterable<GpaCourse> courses) {
  var credits = 0;
  var weighted = 0;
  for (final course in courses) {
    final points = gradePoints[course.grade];
    if (course.credits <= 0 || points == null) continue;
    credits += course.credits;
    weighted += course.credits * points;
  }
  return GpaTotals(credits, weighted);
}

GpaTotals calculateCgpa(Iterable<SemesterResult> savedResults) =>
    calculateGpa(savedResults.expand((result) => result.courses));
