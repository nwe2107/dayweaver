import 'package:collection/collection.dart';
import 'package:device_calendar_plus/device_calendar_plus.dart';

import '../models/time_interval.dart';

class CalendarService {
  CalendarService({DeviceCalendar? calendar})
    : _calendar = calendar ?? DeviceCalendar.instance;

  static const String dayWeaverCalendarName = 'DayWeaver';
  static const String dayWeaverEventPrefix = '[DayWeaver]';

  final DeviceCalendar _calendar;

  Future<CalendarPermissionStatus> hasPermissions() {
    return _calendar.hasPermissions();
  }

  Future<CalendarPermissionStatus> requestPermissions() {
    return _calendar.requestPermissions();
  }

  Future<void> openAppSettings() {
    return _calendar.openAppSettings();
  }

  /// Returns only writable calendars because DayWeaver creates work blocks.
  Future<List<Calendar>> listWritableCalendars() async {
    final calendars = await _calendar.listCalendars();
    final writable = calendars.where((calendar) => !calendar.readOnly).toList()
      ..sort((left, right) => left.name.compareTo(right.name));

    return writable;
  }

  Future<String?> ensureDayWeaverCalendar() async {
    final calendars = await listWritableCalendars();
    final existing = calendars.firstWhereOrNull(
      (calendar) => calendar.name == dayWeaverCalendarName,
    );
    if (existing != null) {
      return existing.id;
    }

    try {
      return await _calendar.createCalendar(name: dayWeaverCalendarName);
    } catch (_) {
      return null;
    }
  }

  /// Reads busy time by flattening device events into merged intervals.
  Future<List<TimeInterval>> listBusyIntervals({
    required DateTime rangeStart,
    required DateTime rangeEnd,
    List<String>? calendarIds,
    bool includeDayWeaverManaged = false,
  }) async {
    final events = await _calendar.listEvents(
      rangeStart,
      rangeEnd,
      calendarIds: calendarIds,
    );

    final blockingEvents = includeDayWeaverManaged
        ? events
        : events.where((event) => !isDayWeaverManaged(event)).toList();

    final intervals = blockingEvents
        .map(
          (event) => TimeInterval(
            start: _max(rangeStart, event.startDate),
            end: _min(rangeEnd, event.endDate),
          ),
        )
        .where((interval) => interval.isValid)
        .toList();

    return _mergeIntervals(intervals);
  }

  Future<List<Event>> listEventsForDay(
    DateTime day, {
    List<String>? calendarIds,
  }) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));

    return _calendar.listEvents(start, end, calendarIds: calendarIds);
  }

  /// Deletes DayWeaver-managed events in a planning range before writing a refreshed plan.
  Future<int> deleteManagedEventsInRange({
    required DateTime rangeStart,
    required DateTime rangeEnd,
    required List<String> calendarIds,
  }) async {
    final events = await _calendar.listEvents(
      rangeStart,
      rangeEnd,
      calendarIds: calendarIds,
    );

    final managedEventIds = events
        .where(isDayWeaverManaged)
        .map((event) => event.eventId)
        .toSet();

    for (final eventId in managedEventIds) {
      await _calendar.deleteEvent(eventId: eventId);
    }

    return managedEventIds.length;
  }

  /// Creates a recognizable assistant-owned work block in the user's calendar.
  Future<String> createTaskBlockEvent({
    required String calendarId,
    required String taskTitle,
    required String taskId,
    required String planId,
    required DateTime startAt,
    required DateTime endAt,
  }) {
    return _calendar.createEvent(
      calendarId: calendarId,
      title: '$dayWeaverEventPrefix $taskTitle',
      startDate: startAt,
      endDate: endAt,
      description:
          'Created by DayWeaver.\n'
          'DAYWEAVER_TASK_ID:$taskId\n'
          'DAYWEAVER_PLAN_ID:$planId',
      availability: EventAvailability.busy,
    );
  }

  bool isDayWeaverManaged(Event event) {
    return event.title.startsWith(dayWeaverEventPrefix);
  }

  List<TimeInterval> _mergeIntervals(List<TimeInterval> intervals) {
    if (intervals.isEmpty) {
      return const [];
    }

    intervals.sort((left, right) => left.start.compareTo(right.start));

    final merged = <TimeInterval>[];
    var current = intervals.first;

    for (final next in intervals.skip(1)) {
      if (!next.start.isAfter(current.end)) {
        current = TimeInterval(
          start: current.start,
          end: _max(current.end, next.end),
        );
        continue;
      }

      merged.add(current);
      current = next;
    }

    merged.add(current);
    return merged;
  }

  static DateTime _max(DateTime a, DateTime b) {
    return a.isAfter(b) ? a : b;
  }

  static DateTime _min(DateTime a, DateTime b) {
    return a.isBefore(b) ? a : b;
  }
}
