class StudyProfile {
  const StudyProfile({
    required this.displayName,
    required this.currentSemester,
  });

  final String displayName;
  final int currentSemester;

  static String? validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Enter a display name.';
    if (name.length > 60) return 'Use 60 characters or fewer.';
    return null;
  }

  static bool isValidSemester(int? semester) =>
      semester != null && semester >= 1 && semester <= 7;

  static StudyProfile? fromMap(Map<String, dynamic>? data) {
    final name = data?['displayName'];
    final semester = data?['currentSemester'];
    if (name is! String ||
        validateName(name) != null ||
        semester is! int ||
        !isValidSemester(semester)) {
      return null;
    }
    return StudyProfile(displayName: name.trim(), currentSemester: semester);
  }

  Map<String, dynamic> toMap() => {
    'displayName': displayName.trim(),
    'currentSemester': currentSemester,
  };
}
