import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/plan_model.dart';
import '../../../models/plan_status.dart';
import '../../../models/task_model.dart';
import '../../../state/providers.dart';

class PlanPreviewPage extends ConsumerWidget {
  const PlanPreviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final latestPlan = ref.watch(latestPlanProvider).value;
    final planState = ref.watch(planControllerProvider);
    final tasks = ref.watch(tasksProvider).value ?? const <TaskModel>[];

    if (planState.value == null && latestPlan != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(planControllerProvider.notifier).loadPlan(latestPlan);
      });
    }

    final plan = planState.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Plan preview')),
      body: planState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _PlanError(message: error.toString()),
        data: (_) {
          if (plan == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('No proposed plan yet.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () async {
                      await ref
                          .read(planControllerProvider.notifier)
                          .generatePlan(daySpan: 1);
                    },
                    child: const Text('Generate tomorrow plan'),
                  ),
                ],
              ),
            );
          }

          return _PlanContent(
            plan: plan,
            tasks: tasks,
            onConfirm: () async {
              try {
                await ref
                    .read(planControllerProvider.notifier)
                    .confirmCurrentPlan();
                if (!context.mounted) {
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Plan synced to calendar.')),
                );
              } catch (error) {
                if (!context.mounted) {
                  return;
                }
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(error.toString())));
              }
            },
            onReject: () async {
              await ref
                  .read(planControllerProvider.notifier)
                  .rejectCurrentPlan();
            },
          );
        },
      ),
    );
  }
}

class _PlanContent extends StatelessWidget {
  const _PlanContent({
    required this.plan,
    required this.tasks,
    required this.onConfirm,
    required this.onReject,
  });

  final PlanModel plan;
  final List<TaskModel> tasks;
  final Future<void> Function() onConfirm;
  final Future<void> Function() onReject;

  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat.yMMMd().add_Hm();
    final titleByTaskId = {
      for (final task in tasks) task.id: task.title,
      for (final entry in plan.taskTitles.entries) entry.key: entry.value,
    };

    final unscheduledEntries = plan.unscheduledTaskIds
        .map(
          (taskId) => (
            title: titleByTaskId[taskId] ?? taskId,
            reason: plan.unscheduledReasons[taskId],
          ),
        )
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Chip(label: Text(plan.status.name.toUpperCase())),
            const SizedBox(width: 8),
            Text(
              '${formatter.format(plan.rangeStart)} - ${formatter.format(plan.rangeEnd)}',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(plan.explanation),
        const SizedBox(height: 4),
        Text(
          'Conflicts avoided: ${plan.inputsSnapshot['busyIntervalCount'] ?? 0}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Text('Blocks', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (plan.blocks.isEmpty)
          const Text('No blocks generated.')
        else
          for (final block in plan.blocks)
            Card(
              child: ListTile(
                title: Text(titleByTaskId[block.taskId] ?? block.taskId),
                subtitle: Text(
                  '${formatter.format(block.startAt)} → ${DateFormat.Hm().format(block.endAt)}',
                ),
                trailing: block.eventId == null
                    ? const Text('Draft')
                    : const Icon(Icons.check_circle, color: Colors.green),
              ),
            ),
        const SizedBox(height: 16),
        Text('Unscheduled', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (unscheduledEntries.isEmpty)
          const Text('All eligible tasks were scheduled.')
        else
          for (final entry in unscheduledEntries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.title),
              subtitle: entry.reason == null ? null : Text(entry.reason!),
              leading: const Icon(Icons.warning_amber_rounded),
            ),
        const SizedBox(height: 16),
        if (plan.status == PlanStatus.proposed)
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(Icons.sync),
                  label: const Text('Confirm & Sync to Calendar'),
                ),
              ),
            ],
          ),
        if (plan.status == PlanStatus.proposed)
          TextButton(onPressed: onReject, child: const Text('Reject proposal')),
      ],
    );
  }
}

class _PlanError extends StatelessWidget {
  const _PlanError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(padding: const EdgeInsets.all(16), child: Text(message)),
    );
  }
}
