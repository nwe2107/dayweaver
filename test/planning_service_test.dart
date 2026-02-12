import 'package:dayweaver/models/task_model.dart';
import 'package:dayweaver/models/task_status.dart';
import 'package:dayweaver/models/time_interval.dart';
import 'package:dayweaver/services/planning_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlanningService buffer rules', () {
    final service = PlanningService();

    test('adds at least 5 minutes between short task blocks', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'short-a',
            estimateMinutes: 25,
            dueAt: _at(9, 0),
            createdAt: _at(7, 0),
          ),
          _task(
            id: 'short-b',
            estimateMinutes: 25,
            dueAt: _at(9, 5),
            createdAt: _at(7, 5),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(10, 0))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.unscheduledTaskIds, isEmpty);
      expect(result.blocks.length, 2);

      expect(result.blocks[0].startAt, _at(8, 0));
      expect(result.blocks[0].endAt, _at(8, 25));

      expect(result.blocks[1].startAt, _at(8, 30));
      expect(result.blocks[1].endAt, _at(8, 55));
    });

    test('uses larger buffers for longer tasks', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'long',
            estimateMinutes: 120,
            dueAt: _at(9, 0),
            createdAt: _at(7, 0),
          ),
          _task(
            id: 'short',
            estimateMinutes: 30,
            dueAt: _at(9, 10),
            createdAt: _at(7, 5),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(12, 0))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.unscheduledTaskIds, isEmpty);
      expect(result.blocks.length, 2);

      expect(result.blocks[0].startAt, _at(8, 0));
      expect(result.blocks[0].endAt, _at(10, 0));

      // 120 minutes -> ceil(120/45)=3 -> 15 minute buffer
      expect(result.blocks[1].startAt, _at(10, 15));
      expect(result.blocks[1].endAt, _at(10, 45));
    });

    test('caps buffer at 30 minutes for very long tasks', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'deep-work',
            estimateMinutes: 600,
            dueAt: _at(9, 0),
            createdAt: _at(7, 0),
          ),
          _task(
            id: 'follow-up',
            estimateMinutes: 30,
            dueAt: _at(9, 10),
            createdAt: _at(7, 5),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(19, 0))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.unscheduledTaskIds, isEmpty);
      expect(result.blocks.length, 2);

      expect(result.blocks[0].startAt, _at(8, 0));
      expect(result.blocks[0].endAt, _at(18, 0));

      // 600 minutes would imply >30m break, but capped at 30.
      expect(result.blocks[1].startAt, _at(18, 30));
      expect(result.blocks[1].endAt, _at(19, 0));
    });

    test('can leave tasks unscheduled when required break does not fit', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'first-hour',
            estimateMinutes: 60,
            dueAt: _at(9, 0),
            createdAt: _at(7, 0),
          ),
          _task(
            id: 'second-hour',
            estimateMinutes: 60,
            dueAt: _at(9, 10),
            createdAt: _at(7, 5),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(10, 5))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.blocks.length, 1);
      expect(result.blocks.first.taskId, 'first-hour');
      expect(result.blocks.first.startAt, _at(8, 0));
      expect(result.blocks.first.endAt, _at(9, 0));

      expect(result.unscheduledTaskIds, ['second-hour']);
    });
  });
}

TaskModel _task({
  required String id,
  required int estimateMinutes,
  required DateTime dueAt,
  required DateTime createdAt,
  int priority = 2,
}) {
  return TaskModel(
    id: id,
    title: id,
    dueAt: dueAt,
    estimateMinutes: estimateMinutes,
    priority: priority,
    status: TaskStatus.todo,
    scheduledEventIds: const [],
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

DateTime _at(int hour, int minute) {
  return DateTime(2026, 2, 13, hour, minute);
}
