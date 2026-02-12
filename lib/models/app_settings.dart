import 'package:cloud_firestore/cloud_firestore.dart';

import 'time_interval.dart';

class AppSettings {
  const AppSettings({
    required this.targetCalendarId,
    required this.workDayStartHour,
    required this.workDayEndHour,
    required this.updatedAt,
  });

  final String targetCalendarId;
  final int workDayStartHour;
  final int workDayEndHour;
  final DateTime updatedAt;

  factory AppSettings.defaults({String? calendarId}) {
    return AppSettings(
      targetCalendarId: calendarId ?? '',
      workDayStartHour: 8,
      workDayEndHour: 22,
      updatedAt: DateTime.now(),
    );
  }

  factory AppSettings.fromMap(Map<String, dynamic> data) {
    return AppSettings(
      targetCalendarId: data['targetCalendarId'] as String? ?? '',
      workDayStartHour: (data['workDayStartHour'] as num?)?.toInt() ?? 8,
      workDayEndHour: (data['workDayEndHour'] as num?)?.toInt() ?? 22,
      updatedAt: _readDate(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'targetCalendarId': targetCalendarId,
      'workDayStartHour': workDayStartHour,
      'workDayEndHour': workDayEndHour,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  AppSettings copyWith({
    String? targetCalendarId,
    int? workDayStartHour,
    int? workDayEndHour,
    DateTime? updatedAt,
  }) {
    return AppSettings(
      targetCalendarId: targetCalendarId ?? this.targetCalendarId,
      workDayStartHour: workDayStartHour ?? this.workDayStartHour,
      workDayEndHour: workDayEndHour ?? this.workDayEndHour,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  TimeInterval workWindowForDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day, workDayStartHour);
    final end = DateTime(day.year, day.month, day.day, workDayEndHour);

    return TimeInterval(start: start, end: end);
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
