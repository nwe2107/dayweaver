import '../models/plan_block.dart';
import '../models/task_model.dart';
import '../models/task_status.dart';
import '../models/time_interval.dart';

class PlanComputationResult {
  const PlanComputationResult({
    required this.blocks,
    required this.unscheduledTaskIds,
    required this.busyIntervals,
    required this.freeIntervals,
    required this.explanation,
  });

  final List<PlanBlock> blocks;
  final List<String> unscheduledTaskIds;
  final List<TimeInterval> busyIntervals;
  final List<TimeInterval> freeIntervals;
  final String explanation;
}

class PlanningService {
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
    final freeIntervals = _buildFreeIntervals(workWindows, mergedBusy);
    final mutableFree = List<TimeInterval>.from(freeIntervals);

    final blocks = <PlanBlock>[];
    final unscheduled = <String>[];

    for (final task in openTasks) {
      final duration = Duration(
        minutes: task.estimateMinutes.clamp(1, 24 * 60),
      );
      final targetIndex = mutableFree.indexWhere(
        (interval) => interval.duration >= duration,
      );

      if (targetIndex < 0) {
        unscheduled.add(task.id);
        continue;
      }

      final selectedInterval = mutableFree[targetIndex];
      final startAt = selectedInterval.start;
      final endAt = startAt.add(duration);

      blocks.add(
        PlanBlock(
          taskId: task.id,
          startAt: startAt,
          endAt: endAt,
          calendarId: calendarId,
          eventId: null,
        ),
      );

      if (endAt.isAtSameMomentAs(selectedInterval.end)) {
        mutableFree.removeAt(targetIndex);
      } else {
        mutableFree[targetIndex] = TimeInterval(
          start: endAt,
          end: selectedInterval.end,
        );
      }
    }

    final explanation =
        'Scheduled tasks by due date first, then priority, '
        'then creation order. Existing calendar events were treated as busy and '
        'never overwritten.';

    return PlanComputationResult(
      blocks: blocks,
      unscheduledTaskIds: unscheduled,
      busyIntervals: mergedBusy,
      freeIntervals: freeIntervals,
      explanation: explanation,
    );
  }

  int _compareTasks(TaskModel left, TaskModel right) {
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

  static DateTime _max(DateTime a, DateTime b) {
    return a.isAfter(b) ? a : b;
  }

  static DateTime _min(DateTime a, DateTime b) {
    return a.isBefore(b) ? a : b;
  }
}
