import 'package:cloud_firestore/cloud_firestore.dart';

class PlanBlock {
  const PlanBlock({
    required this.taskId,
    required this.startAt,
    required this.endAt,
    required this.calendarId,
    required this.eventId,
  });

  final String taskId;
  final DateTime startAt;
  final DateTime endAt;
  final String calendarId;
  final String? eventId;

  factory PlanBlock.fromMap(Map<String, dynamic> map) {
    return PlanBlock(
      taskId: map['taskId'] as String? ?? '',
      startAt: _readDate(map['startAt']),
      endAt: _readDate(map['endAt']),
      calendarId: map['calendarId'] as String? ?? '',
      eventId: map['eventId'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'taskId': taskId,
      'startAt': Timestamp.fromDate(startAt),
      'endAt': Timestamp.fromDate(endAt),
      'calendarId': calendarId,
      'eventId': eventId,
    };
  }

  PlanBlock copyWith({
    String? taskId,
    DateTime? startAt,
    DateTime? endAt,
    String? calendarId,
    String? eventId,
    bool clearEventId = false,
  }) {
    return PlanBlock(
      taskId: taskId ?? this.taskId,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      calendarId: calendarId ?? this.calendarId,
      eventId: clearEventId ? null : eventId ?? this.eventId,
    );
  }

  static DateTime _readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return DateTime.now();
  }
}
