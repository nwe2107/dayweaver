import 'package:dayweaver/models/task_availability.dart';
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
            dueAt: _at(20, 0),
            createdAt: _at(7, 0),
          ),
          _task(
            id: 'short',
            estimateMinutes: 30,
            dueAt: _at(20, 30),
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
            dueAt: _at(23, 0),
            createdAt: _at(7, 0),
          ),
          _task(
            id: 'follow-up',
            estimateMinutes: 30,
            dueAt: _at(23, 30),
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

    test(
      'allows placing a task near interval end even when break overflows',
      () {
        final result = service.buildPlan(
          tasks: [
            _task(
              id: 'near-end',
              estimateMinutes: 55,
              dueAt: _at(12, 0),
              createdAt: _at(7, 0),
            ),
            _task(
              id: 'follow-up',
              estimateMinutes: 20,
              dueAt: _at(13, 0),
              createdAt: _at(7, 5),
            ),
          ],
          workWindows: [TimeInterval(start: _at(8, 0), end: _at(10, 0))],
          busyIntervals: [TimeInterval(start: _at(9, 0), end: _at(9, 30))],
          calendarId: 'calendar',
        );

        expect(result.unscheduledTaskIds, isEmpty);
        expect(result.blocks.length, 2);
        expect(result.blocks[0].taskId, 'near-end');
        expect(result.blocks[0].startAt, _at(8, 0));
        expect(result.blocks[0].endAt, _at(8, 55));
        expect(result.blocks[1].taskId, 'follow-up');
        expect(result.blocks[1].startAt, _at(9, 35));
        expect(result.blocks[1].endAt, _at(9, 55));
      },
    );

    test('keeps dynamic buffer after an existing busy event', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'after-meeting',
            estimateMinutes: 45,
            dueAt: _at(23, 0),
            createdAt: _at(7, 0),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(12, 0))],
        busyIntervals: [TimeInterval(start: _at(8, 0), end: _at(10, 0))],
        calendarId: 'calendar',
      );

      expect(result.unscheduledTaskIds, isEmpty);
      expect(result.blocks.length, 1);
      // 120-minute busy event -> 15-minute buffer after event end.
      expect(result.blocks.single.startAt, _at(10, 15));
      expect(result.blocks.single.endAt, _at(11, 0));
    });

    test('keeps dynamic buffer before an existing busy event', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'too-close-before-meeting',
            estimateMinutes: 110,
            dueAt: _at(13, 0),
            createdAt: _at(7, 0),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(13, 0))],
        busyIntervals: [TimeInterval(start: _at(10, 0), end: _at(12, 0))],
        calendarId: 'calendar',
      );

      expect(result.blocks, isEmpty);
      expect(result.unscheduledTaskIds, ['too-close-before-meeting']);
      expect(
        result.unscheduledReasons['too-close-before-meeting'],
        'No free slot in the planning window.',
      );
    });
  });

  group('PlanningService availability constraints', () {
    final service = PlanningService();

    test('aligns task start with allowed service window', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'car-service',
            estimateMinutes: 60,
            dueAt: _at(9, 0),
            createdAt: _at(7, 0),
            availability: const TaskAvailability(
              enabled: true,
              allowedWeekdays: [5],
              startMinute: 8 * 60,
              endMinute: 15 * 60,
            ),
          ),
        ],
        workWindows: [TimeInterval(start: _at(7, 0), end: _at(18, 0))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.unscheduledTaskIds, isEmpty);
      expect(result.blocks.single.startAt, _at(8, 0));
      expect(result.blocks.single.endAt, _at(9, 0));
    });

    test('keeps restricted task unscheduled on disallowed weekday', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'weekday-only',
            estimateMinutes: 45,
            dueAt: _at(9, 0),
            createdAt: _at(7, 0),
            availability: const TaskAvailability(
              enabled: true,
              allowedWeekdays: [1, 2, 3, 4],
              startMinute: 8 * 60,
              endMinute: 15 * 60,
            ),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(12, 0))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.blocks, isEmpty);
      expect(result.unscheduledTaskIds, ['weekday-only']);
      expect(
        result.unscheduledReasons['weekday-only'],
        'No free slot inside allowed days/hours.',
      );
    });

    test('applies constraints together with busy intervals', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'service-slot',
            estimateMinutes: 60,
            dueAt: _at(14, 0),
            createdAt: _at(7, 0),
            availability: const TaskAvailability(
              enabled: true,
              allowedWeekdays: [5],
              startMinute: 8 * 60,
              endMinute: 15 * 60,
            ),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(16, 0))],
        busyIntervals: [TimeInterval(start: _at(8, 0), end: _at(10, 0))],
        calendarId: 'calendar',
      );

      expect(result.unscheduledTaskIds, isEmpty);
      expect(result.blocks.single.startAt, _at(10, 15));
      expect(result.blocks.single.endAt, _at(11, 15));
    });

    test('prioritizes constrained tasks to avoid missing narrow windows', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'flexible-long',
            estimateMinutes: 360,
            dueAt: _at(23, 0),
            createdAt: _at(7, 0),
          ),
          _task(
            id: 'car-service-window',
            estimateMinutes: 60,
            dueAt: _at(23, 0),
            createdAt: _at(7, 5),
            availability: const TaskAvailability(
              enabled: true,
              allowedWeekdays: [5],
              startMinute: 8 * 60,
              endMinute: 10 * 60,
            ),
          ),
        ],
        workWindows: [TimeInterval(start: _at(8, 0), end: _at(18, 0))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.unscheduledTaskIds, isEmpty);
      expect(result.blocks.length, 2);
      expect(result.blocks[0].taskId, 'car-service-window');
      expect(result.blocks[0].startAt, _at(8, 0));
      expect(result.blocks[0].endAt, _at(9, 0));
      expect(result.blocks[1].taskId, 'flexible-long');
    });

    test('does not schedule a task after its due date', () {
      final result = service.buildPlan(
        tasks: [
          _task(
            id: 'urgent',
            estimateMinutes: 45,
            dueAt: _at(8, 30),
            createdAt: _at(7, 0),
          ),
        ],
        workWindows: [TimeInterval(start: _at(9, 0), end: _at(12, 0))],
        busyIntervals: const [],
        calendarId: 'calendar',
      );

      expect(result.blocks, isEmpty);
      expect(result.unscheduledTaskIds, ['urgent']);
      expect(
        result.unscheduledReasons['urgent'],
        'No free slot before due date.',
      );
    });
  });
}

TaskModel _task({
  required String id,
  required int estimateMinutes,
  required DateTime dueAt,
  required DateTime createdAt,
  int priority = 2,
  TaskAvailability availability = const TaskAvailability.disabled(),
}) {
  return TaskModel(
    id: id,
    title: id,
    dueAt: dueAt,
    estimateMinutes: estimateMinutes,
    priority: priority,
    status: TaskStatus.todo,
    availability: availability,
    scheduledEventIds: const [],
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

DateTime _at(int hour, int minute) {
  return DateTime(2026, 2, 13, hour, minute);
}
