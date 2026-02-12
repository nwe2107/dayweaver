class TaskAvailability {
  const TaskAvailability({
    required this.enabled,
    required this.allowedWeekdays,
    required this.startMinute,
    required this.endMinute,
  });

  const TaskAvailability.disabled()
    : enabled = false,
      allowedWeekdays = const [1, 2, 3, 4, 5, 6, 7],
      startMinute = 0,
      endMinute = 24 * 60 - 1;

  final bool enabled;
  final List<int> allowedWeekdays;
  final int startMinute;
  final int endMinute;

  factory TaskAvailability.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      return const TaskAvailability.disabled();
    }

    final weekdays = ((map['allowedWeekdays'] as List?) ?? const [])
        .whereType<num>()
        .map((value) => value.toInt())
        .where((value) => value >= 1 && value <= 7)
        .toList(growable: false);

    return TaskAvailability(
      enabled: map['enabled'] as bool? ?? false,
      allowedWeekdays: weekdays.isEmpty
          ? const [1, 2, 3, 4, 5, 6, 7]
          : weekdays,
      startMinute: (map['startMinute'] as num?)?.toInt() ?? 0,
      endMinute: (map['endMinute'] as num?)?.toInt() ?? (24 * 60 - 1),
    ).normalized;
  }

  Map<String, dynamic> toMap() {
    return {
      'enabled': enabled,
      'allowedWeekdays': allowedWeekdays,
      'startMinute': startMinute,
      'endMinute': endMinute,
    };
  }

  TaskAvailability copyWith({
    bool? enabled,
    List<int>? allowedWeekdays,
    int? startMinute,
    int? endMinute,
  }) {
    return TaskAvailability(
      enabled: enabled ?? this.enabled,
      allowedWeekdays: allowedWeekdays ?? this.allowedWeekdays,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
    ).normalized;
  }

  TaskAvailability get normalized {
    final weekdays =
        allowedWeekdays
            .where((value) => value >= 1 && value <= 7)
            .toSet()
            .toList(growable: false)
          ..sort();

    final safeStart = startMinute.clamp(0, 24 * 60 - 2);
    final safeEnd = endMinute.clamp(1, 24 * 60 - 1);

    final adjustedEnd = safeEnd <= safeStart ? safeStart + 1 : safeEnd;

    return TaskAvailability(
      enabled: enabled,
      allowedWeekdays: weekdays.isEmpty
          ? const [1, 2, 3, 4, 5, 6, 7]
          : weekdays,
      startMinute: safeStart,
      endMinute: adjustedEnd,
    );
  }

  bool allowsWeekday(int weekday) {
    return allowedWeekdays.contains(weekday);
  }
}
