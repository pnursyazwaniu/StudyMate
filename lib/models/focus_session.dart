class FocusSession {
  const FocusSession({
    required this.id,
    required this.minutes,
    required this.completedAt,
  });

  final String id;
  final int minutes;
  final DateTime completedAt;
}
