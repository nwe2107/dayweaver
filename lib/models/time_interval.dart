class TimeInterval {
  const TimeInterval({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);

  bool get isValid => end.isAfter(start);

  bool overlaps(TimeInterval other) {
    return start.isBefore(other.end) && end.isAfter(other.start);
  }

  Map<String, dynamic> toMap() {
    return {'startAt': start.toIso8601String(), 'endAt': end.toIso8601String()};
  }
}
