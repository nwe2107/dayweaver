import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../models/plan_block.dart';
import '../models/plan_model.dart';
import '../models/plan_status.dart';
import '../models/time_interval.dart';
import 'providers.dart';

class PlanController extends StateNotifier<AsyncValue<PlanModel?>> {
  PlanController(this.ref) : super(const AsyncValue.data(null));

  final Ref ref;

  /// Generates and stores a proposed plan for tomorrow or the next 7 days.
  Future<void> generatePlan({int daySpan = 1}) async {
    final normalizedSpan = daySpan.clamp(1, 7);
    state = const AsyncValue.loading();

    state = await AsyncValue.guard(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) {
        throw StateError('Sign-in is required before generating a plan.');
      }

      final settings = await ref.read(settingsProvider.future);
      if (settings == null || settings.targetCalendarId.trim().isEmpty) {
        throw StateError('Select a target calendar in Settings first.');
      }

      final tasks = await ref.read(tasksProvider.future);

      final startDay = _tomorrow();
      final workWindows = List<TimeInterval>.generate(normalizedSpan, (index) {
        final day = startDay.add(Duration(days: index));
        return settings.workWindowForDay(day);
      });

      final busyIntervals = await ref
          .read(calendarServiceProvider)
          .listBusyIntervals(
            rangeStart: workWindows.first.start,
            rangeEnd: workWindows.last.end,
          );

      final planningResult = ref
          .read(planningServiceProvider)
          .buildPlan(
            tasks: tasks,
            workWindows: workWindows,
            busyIntervals: busyIntervals,
            calendarId: settings.targetCalendarId,
          );

      final taskTitles = {for (final task in tasks) task.id: task.title};

      final proposedPlan = PlanModel(
        id: '',
        rangeStart: workWindows.first.start,
        rangeEnd: workWindows.last.end,
        createdAt: DateTime.now(),
        status: PlanStatus.proposed,
        blocks: planningResult.blocks,
        unscheduledTaskIds: planningResult.unscheduledTaskIds,
        unscheduledReasons: planningResult.unscheduledReasons,
        explanation: planningResult.explanation,
        inputsSnapshot: {
          'daySpan': normalizedSpan,
          'taskCount': tasks.length,
          'busyIntervalCount': planningResult.busyIntervals.length,
          'freeIntervalCount': planningResult.freeIntervals.length,
          'busyIntervals': planningResult.busyIntervals
              .map((interval) => interval.toMap())
              .toList(growable: false),
          'generatedAt': Timestamp.fromDate(DateTime.now()),
        },
        taskTitles: taskTitles,
      );

      final savedPlan = await ref
          .read(firestoreServiceProvider)
          .createPlan(user.uid, proposedPlan);

      ref.invalidate(latestPlanProvider);
      ref.read(planHorizonDaysProvider.notifier).state = normalizedSpan;
      return savedPlan;
    });
  }

  /// Writes draft blocks to the device calendar and marks the plan confirmed.
  Future<void> confirmCurrentPlan() async {
    final current = state.value;
    if (current == null) {
      throw StateError('Generate a plan before confirming.');
    }

    if (current.status == PlanStatus.confirmed) {
      return;
    }

    state = const AsyncValue.loading();

    state = await AsyncValue.guard(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) {
        throw StateError('Sign-in is required before confirming a plan.');
      }

      final tasks = await ref.read(tasksProvider.future);
      final settings = await ref.read(settingsProvider.future);
      final titleByTaskId = {
        for (final entry in current.taskTitles.entries) entry.key: entry.value,
        for (final task in tasks) task.id: task.title,
      };

      final calendarService = ref.read(calendarServiceProvider);
      final firestoreService = ref.read(firestoreServiceProvider);

      // Replace prior DayWeaver blocks in this range so re-plans can move tasks.
      final planCalendarIds = {
        for (final block in current.blocks)
          if (block.calendarId.trim().isNotEmpty) block.calendarId,
      };
      if (planCalendarIds.isEmpty &&
          settings != null &&
          settings.targetCalendarId.trim().isNotEmpty) {
        planCalendarIds.add(settings.targetCalendarId);
      }

      if (planCalendarIds.isNotEmpty) {
        await calendarService.deleteManagedEventsInRange(
          rangeStart: current.rangeStart,
          rangeEnd: current.rangeEnd,
          calendarIds: planCalendarIds.toList(growable: false),
        );
      }

      final confirmedBlocks = <PlanBlock>[];
      final eventIdsByTask = <String, List<String>>{};

      for (final block in current.blocks) {
        final title = titleByTaskId[block.taskId] ?? 'Task';
        final eventId = await calendarService.createTaskBlockEvent(
          calendarId: block.calendarId,
          taskTitle: title,
          taskId: block.taskId,
          planId: current.id,
          startAt: block.startAt,
          endAt: block.endAt,
        );

        confirmedBlocks.add(block.copyWith(eventId: eventId));
        eventIdsByTask.putIfAbsent(block.taskId, () => <String>[]).add(eventId);
      }

      for (final entry in eventIdsByTask.entries) {
        await firestoreService.appendTaskEventIds(
          user.uid,
          entry.key,
          entry.value,
        );
      }

      final confirmedPlan = current.copyWith(
        status: PlanStatus.confirmed,
        blocks: confirmedBlocks,
      );

      await firestoreService.updatePlan(user.uid, confirmedPlan);
      ref.invalidate(tasksProvider);
      ref.invalidate(latestPlanProvider);

      return confirmedPlan;
    });
  }

  Future<void> rejectCurrentPlan() async {
    final plan = state.value;
    final user = ref.read(currentUserProvider);
    if (plan == null || user == null) {
      return;
    }

    final rejected = plan.copyWith(status: PlanStatus.rejected);
    await ref.read(firestoreServiceProvider).updatePlan(user.uid, rejected);
    state = AsyncValue.data(rejected);
    ref.invalidate(latestPlanProvider);
  }

  void loadPlan(PlanModel? plan) {
    if (plan == null) {
      return;
    }

    final current = state.value;
    if (current?.id == plan.id) {
      return;
    }

    state = AsyncValue.data(plan);
  }

  DateTime _tomorrow() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.add(const Duration(days: 1));
  }
}
