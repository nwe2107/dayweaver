import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../models/plan_status.dart';
import '../../../models/task_model.dart';
import '../../../models/task_status.dart';
import '../../../state/providers.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(tasksProvider);
    final latestPlanAsync = ref.watch(latestPlanProvider);
    final planState = ref.watch(planControllerProvider);

    final allTasks = tasksAsync.value ?? const <TaskModel>[];
    final openTasks =
        allTasks.where((task) => task.status == TaskStatus.todo).toList()
          ..sort(_sortTasksForHome);

    final dueSoon = openTasks.take(8).toList(growable: false);

    final latestPlan = latestPlanAsync.value;
    final unscheduledTasks =
        latestPlan == null ||
            latestPlan.status == PlanStatus.confirmed ||
            latestPlan.unscheduledTaskIds.isEmpty
        ? const <TaskModel>[]
        : latestPlan.unscheduledTaskIds
              .map(
                (taskId) =>
                    allTasks.where((task) => task.id == taskId).firstOrNull,
              )
              .whereType<TaskModel>()
              .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('DayWeaver'),
        actions: [
          IconButton(
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Today', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'Plan unfinished and upcoming tasks into free calendar time.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: planState.isLoading
                    ? null
                    : () => _buildPlan(context, ref, daySpan: 1),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Plan tomorrow'),
              ),
              FilledButton.tonalIcon(
                onPressed: planState.isLoading
                    ? null
                    : () => _buildPlan(context, ref, daySpan: 7),
                icon: const Icon(Icons.view_week),
                label: const Text('Plan next 7 days'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/tasks'),
                icon: const Icon(Icons.task_alt),
                label: const Text('Manage tasks'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/review'),
                icon: const Icon(Icons.fact_check),
                label: const Text('Daily review'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SectionCard(
            title: 'Due soon',
            child: dueSoon.isEmpty
                ? const Text('No open tasks. Add tasks from the Tasks page.')
                : Column(
                    children: [
                      for (final task in dueSoon)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(task.title),
                          subtitle: Text(_taskMeta(task)),
                          trailing: Text('P${task.priority}'),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: 'Unscheduled from latest plan',
            child: unscheduledTasks.isEmpty
                ? const Text('All tasks in the latest proposal were scheduled.')
                : Column(
                    children: [
                      for (final task in unscheduledTasks)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(task.title),
                          subtitle: Text(_taskMeta(task)),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  String _taskMeta(TaskModel task) {
    final due = task.dueAt == null
        ? 'No due date'
        : 'Due ${DateFormat.yMMMd().add_Hm().format(task.dueAt!)}';
    return '$due • ${task.estimateMinutes}m';
  }

  int _sortTasksForHome(TaskModel left, TaskModel right) {
    if (left.dueAt != null && right.dueAt != null) {
      final dueOrder = left.dueAt!.compareTo(right.dueAt!);
      if (dueOrder != 0) {
        return dueOrder;
      }
    } else if (left.dueAt != null && right.dueAt == null) {
      return -1;
    } else if (left.dueAt == null && right.dueAt != null) {
      return 1;
    }

    final priorityOrder = right.priority.compareTo(left.priority);
    if (priorityOrder != 0) {
      return priorityOrder;
    }

    return left.createdAt.compareTo(right.createdAt);
  }

  Future<void> _buildPlan(
    BuildContext context,
    WidgetRef ref, {
    required int daySpan,
  }) async {
    try {
      await ref
          .read(planControllerProvider.notifier)
          .generatePlan(daySpan: daySpan);
      if (context.mounted) {
        context.push('/plan');
      }
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
