class GpaCourse {
  const GpaCourse({required this.code, required this.credits, this.grade});

  final String code;
  final int credits;
  final String? grade;

  factory GpaCourse.fromMap(Map<String, dynamic> data) => GpaCourse(
    code: data['code'] as String,
    credits: data['credits'] as int,
    grade: data['grade'] as String?,
  );

  Map<String, dynamic> toMap() => {
    'code': code,
    'credits': credits,
    'grade': grade,
  };
}

class SemesterResult {
  SemesterResult({required this.semester, required Iterable<GpaCourse> courses})
    : courses = List.unmodifiable(courses);

  final int semester;
  final List<GpaCourse> courses;

  factory SemesterResult.fromMap(Map<String, dynamic> data) => SemesterResult(
    semester: data['semester'] as int,
    courses: (data['courses'] as List).map(
      (course) => GpaCourse.fromMap(Map<String, dynamic>.from(course as Map)),
    ),
  );

  Map<String, dynamic> toMap() => {
    'semester': semester,
    'courses': courses.map((course) => course.toMap()).toList(),
  };
}
