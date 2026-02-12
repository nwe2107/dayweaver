import '../models/plan_block.dart';
import '../models/task_availability.dart';
import '../models/task_model.dart';
import '../models/task_status.dart';
import '../models/time_interval.dart';

class PlanComputationResult {
  const PlanComputationResult({
    required this.blocks,
    required this.unscheduledTaskIds,
    required this.unscheduledReasons,
    required this.busyIntervals,
    required this.freeIntervals,
    required this.explanation,
  });

  final List<PlanBlock> blocks;
  final List<String> unscheduledTaskIds;
  final Map<String, String> unscheduledReasons;
  final List<TimeInterval> busyIntervals;
  final List<TimeInterval> freeIntervals;
  final String explanation;
}

class PlanningService {
  static const int _minimumBreakMinutes = 5;
  static const int _maximumBreakMinutes = 30;
  static const int _breakStepTaskMinutes = 45;

  /// Deterministic scheduler: earliest-fit allocation over free intervals.
  PlanComputationResult buildPlan({
    required List<TaskModel> tasks,
    required List<TimeInterval> workWindows,
    required List<TimeInterval> busyIntervals,
    required String calendarId,
  }) {
    final openTasks =
        tasks.where((task) => task.status == TaskStatus.todo).toList()
          ..sort(_compareTasks);

    final mergedBusy = _mergeIntervals(busyIntervals);
    final bufferedBusy = _applyBusyEventBuffers(mergedBusy);
    final freeIntervals = _buildFreeIntervals(workWindows, bufferedBusy);
    final mutableFree = List<TimeInterval>.from(freeIntervals);

    final blocks = <PlanBlock>[];
    final unscheduled = <String>[];
    final unscheduledReasons = <String, String>{};

    for (var taskIndex = 0; taskIndex < openTasks.length; taskIndex++) {
      final task = openTasks[taskIndex];
      final taskMinutes = task.estimateMinutes.clamp(1, 24 * 60);
      final duration = Duration(minutes: taskMinutes);
      final shouldReserveBreakAfterTask = taskIndex < openTasks.length - 1;
      final breakMinutes = shouldReserveBreakAfterTask
          ? _bufferMinutes(taskMinutes)
          : 0;

      final placement = _findPlacement(
        task: task,
        duration: duration,
        breakMinutes: breakMinutes,
        freeIntervals: mutableFree,
        enforceDueDate: true,
      );

      if (placement == null) {
        unscheduled.add(task.id);
        final placementIgnoringDueDate = task.dueAt == null
            ? null
            : _findPlacement(
                task: task,
                duration: duration,
                breakMinutes: breakMinutes,
                freeIntervals: mutableFree,
                enforceDueDate: false,
              );

        if (placementIgnoringDueDate != null) {
          unscheduledReasons[task.id] = 'No free slot before due date.';
        } else {
          unscheduledReasons[task.id] = task.availability.enabled
              ? 'No free slot inside allowed days/hours.'
              : 'No free slot in the planning window.';
        }
        continue;
      }

      final startAt = placement.startAt;
      final endAt = placement.endAt;

      blocks.add(
        PlanBlock(
          taskId: task.id,
          startAt: startAt,
          endAt: endAt,
          calendarId: calendarId,
          eventId: null,
        ),
      );

      if (!placement.nextCursor.isBefore(placement.interval.end)) {
        mutableFree.removeAt(placement.intervalIndex);
      } else {
        mutableFree[placement.intervalIndex] = TimeInterval(
          start: placement.nextCursor,
          end: placement.interval.end,
        );
      }
    }

    final explanation =
        'Scheduled constrained tasks first (tightest availability first), then due date, '
        'then priority, then creation order. Existing calendar events were treated as busy and '
        'never overwritten. Added recovery buffers around existing calendar events and between '
        'task blocks using '
        'max(5, min(30, ceil(taskMinutes/45) * 5)) minutes. '
        'Tasks with availability rules were only placed in allowed weekdays/hours. '
        'Tasks were not scheduled after their due date.';

    return PlanComputationResult(
      blocks: blocks,
      unscheduledTaskIds: unscheduled,
      unscheduledReasons: unscheduledReasons,
      busyIntervals: mergedBusy,
      freeIntervals: freeIntervals,
      explanation: explanation,
    );
  }

  int _compareTasks(TaskModel left, TaskModel right) {
    final constraintOrder = _constraintRank(
      left,
    ).compareTo(_constraintRank(right));
    if (constraintOrder != 0) {
      return constraintOrder;
    }

    final flexibilityOrder = _availabilityFlexibilityMinutes(
      left,
    ).compareTo(_availabilityFlexibilityMinutes(right));
    if (flexibilityOrder != 0) {
      return flexibilityOrder;
    }

    final leftDue = left.dueAt;
    final rightDue = right.dueAt;

    if (leftDue != null && rightDue != null) {
      final dueOrder = leftDue.compareTo(rightDue);
      if (dueOrder != 0) {
        return dueOrder;
      }
    } else if (leftDue != null && rightDue == null) {
      return -1;
    } else if (leftDue == null && rightDue != null) {
      return 1;
    }

    final priorityOrder = right.priority.compareTo(left.priority);
    if (priorityOrder != 0) {
      return priorityOrder;
    }

    return left.createdAt.compareTo(right.createdAt);
  }

  int _constraintRank(TaskModel task) {
    return task.availability.enabled ? 0 : 1;
  }

  int _availabilityFlexibilityMinutes(TaskModel task) {
    if (!task.availability.enabled) {
      return 7 * 24 * 60;
    }

    return task.availability.allowedWeekdays.length *
        (task.availability.endMinute - task.availability.startMinute);
  }

  List<TimeInterval> _buildFreeIntervals(
    List<TimeInterval> workWindows,
    List<TimeInterval> busyIntervals,
  ) {
    final sortedWindows = List<TimeInterval>.from(workWindows)
      ..sort((left, right) => left.start.compareTo(right.start));

    final freeIntervals = <TimeInterval>[];

    for (final window in sortedWindows) {
      var cursor = window.start;

      final blocking =
          busyIntervals
              .where((busy) => busy.overlaps(window))
              .map(
                (busy) => TimeInterval(
                  start: _max(cursor, busy.start),
                  end: _min(window.end, busy.end),
                ),
              )
              .where((interval) => interval.isValid)
              .toList()
            ..sort((left, right) => left.start.compareTo(right.start));

      for (final block in blocking) {
        if (block.start.isAfter(cursor)) {
          freeIntervals.add(TimeInterval(start: cursor, end: block.start));
        }

        if (block.end.isAfter(cursor)) {
          cursor = block.end;
        }
      }

      if (cursor.isBefore(window.end)) {
        freeIntervals.add(TimeInterval(start: cursor, end: window.end));
      }
    }

    return freeIntervals;
  }

  List<TimeInterval> _mergeIntervals(List<TimeInterval> intervals) {
    if (intervals.isEmpty) {
      return const [];
    }

    final sorted = List<TimeInterval>.from(intervals)
      ..sort((left, right) => left.start.compareTo(right.start));

    final merged = <TimeInterval>[];
    var current = sorted.first;

    for (final next in sorted.skip(1)) {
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

  List<TimeInterval> _applyBusyEventBuffers(List<TimeInterval> busyIntervals) {
    if (busyIntervals.isEmpty) {
      return const [];
    }

    final expandedBusy = busyIntervals
        .map((interval) {
          final durationMinutes = interval.duration.inMinutes.clamp(1, 24 * 60);
          final bufferMinutes = _bufferMinutes(durationMinutes);
          final buffer = Duration(minutes: bufferMinutes);
          return TimeInterval(
            start: interval.start.subtract(buffer),
            end: interval.end.add(buffer),
          );
        })
        .toList(growable: false);

    return _mergeIntervals(expandedBusy);
  }

  int _bufferMinutes(int taskMinutes) {
    final normalizedMinutes = taskMinutes.clamp(1, 24 * 60);
    final breakSteps =
        (normalizedMinutes + _breakStepTaskMinutes - 1) ~/
        _breakStepTaskMinutes;
    final computedBreak = breakSteps * _minimumBreakMinutes;

    return computedBreak.clamp(_minimumBreakMinutes, _maximumBreakMinutes);
  }

  _Placement? _findPlacement({
    required TaskModel task,
    required Duration duration,
    required int breakMinutes,
    required List<TimeInterval> freeIntervals,
    required bool enforceDueDate,
  }) {
    for (var index = 0; index < freeIntervals.length; index++) {
      final interval = freeIntervals[index];

      final candidateStart = _candidateStartForTask(task, interval);
      if (candidateStart == null) {
        continue;
      }

      final endAt = candidateStart.add(duration);
      if (endAt.isAfter(interval.end)) {
        continue;
      }

      if (enforceDueDate && !_isInsideDueDate(task, endAt)) {
        continue;
      }

      if (!_isInsideAllowedWindow(task.availability, candidateStart, endAt)) {
        continue;
      }

      final nextCursor = endAt.add(Duration(minutes: breakMinutes));
      return _Placement(
        intervalIndex: index,
        interval: interval,
        startAt: candidateStart,
        endAt: endAt,
        nextCursor: nextCursor,
      );
    }

    return null;
  }

  DateTime? _candidateStartForTask(TaskModel task, TimeInterval interval) {
    final availability = task.availability;
    if (!availability.enabled) {
      return interval.start;
    }

    if (!availability.allowsWeekday(interval.start.weekday)) {
      return null;
    }

    final allowedWindow = _allowedWindowForDay(
      availability: availability,
      day: interval.start,
    );

    if (allowedWindow == null) {
      return null;
    }

    final alignedStart = _max(interval.start, allowedWindow.start);
    if (!alignedStart.isBefore(interval.end)) {
      return null;
    }

    return alignedStart;
  }

  bool _isInsideAllowedWindow(
    TaskAvailability availability,
    DateTime startAt,
    DateTime endAt,
  ) {
    if (!availability.enabled) {
      return true;
    }

    final allowedWindow = _allowedWindowForDay(
      availability: availability,
      day: startAt,
    );
    if (allowedWindow == null) {
      return false;
    }

    return !startAt.isBefore(allowedWindow.start) &&
        !endAt.isAfter(allowedWindow.end);
  }

  TimeInterval? _allowedWindowForDay({
    required TaskAvailability availability,
    required DateTime day,
  }) {
    if (!availability.allowsWeekday(day.weekday)) {
      return null;
    }

    final dayStart = DateTime(day.year, day.month, day.day);
    final startAt = dayStart.add(Duration(minutes: availability.startMinute));
    final endAt = dayStart.add(Duration(minutes: availability.endMinute));

    if (!endAt.isAfter(startAt)) {
      return null;
    }

    return TimeInterval(start: startAt, end: endAt);
  }

  bool _isInsideDueDate(TaskModel task, DateTime endAt) {
    final dueAt = task.dueAt;
    if (dueAt == null) {
      return true;
    }

    return !endAt.isAfter(dueAt);
  }

  static DateTime _max(DateTime a, DateTime b) {
    return a.isAfter(b) ? a : b;
  }

  static DateTime _min(DateTime a, DateTime b) {
    return a.isBefore(b) ? a : b;
  }
}

class _Placement {
  const _Placement({
    required this.intervalIndex,
    required this.interval,
    required this.startAt,
    required this.endAt,
    required this.nextCursor,
  });

  final int intervalIndex;
  final TimeInterval interval;
  final DateTime startAt;
  final DateTime endAt;
  final DateTime nextCursor;
}
