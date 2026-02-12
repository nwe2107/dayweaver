import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/task_model.dart';
import '../../../state/providers.dart';
import 'task_editor_sheet.dart';

class TasksPage extends ConsumerWidget {
  const TasksPage({super.key});

  static const Map<int, String> _weekdayLabel = {
    1: 'Mon',
    2: 'Tue',
    3: 'Wed',
    4: 'Thu',
    5: 'Fri',
    6: 'Sat',
    7: 'Sun',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(tasksProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add task'),
      ),
      body: tasksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text(error.toString())),
        data: (tasks) {
          if (tasks.isEmpty) {
            return const Center(
              child: Text('No tasks yet. Create your first task.'),
            );
          }

          final sortedTasks = List<TaskModel>.from(tasks)
            ..sort((left, right) {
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
            });

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: sortedTasks.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final task = sortedTasks[index];

              return Card(
                child: ListTile(
                  onTap: () => _openEditor(context, ref, existingTask: task),
                  title: Text(task.title),
                  subtitle: Text(_taskSubtitle(task)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Chip(label: Text('P${task.priority}')),
                      IconButton(
                        onPressed: () async {
                          final user = ref.read(currentUserProvider);
                          if (user == null) {
                            return;
                          }
                          await ref
                              .read(firestoreServiceProvider)
                              .deleteTask(user.uid, task.id);
                        },
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _taskSubtitle(TaskModel task) {
    final dueText = task.dueAt == null
        ? 'No due date'
        : DateFormat.yMMMd().add_Hm().format(task.dueAt!);
    final restrictions = task.availability.enabled
        ? ' • ${_availabilitySummary(task)}'
        : '';
    return '$dueText • ${task.estimateMinutes}m • ${task.status.name.toUpperCase()}$restrictions';
  }

  String _availabilitySummary(TaskModel task) {
    final weekdays = task.availability.allowedWeekdays
        .map((weekday) => _weekdayLabel[weekday] ?? '?')
        .join('/');
    final startMinute = task.availability.startMinute;
    final endMinute = task.availability.endMinute;
    final start =
        '${(startMinute ~/ 60).toString().padLeft(2, '0')}:${(startMinute % 60).toString().padLeft(2, '0')}';
    final end =
        '${(endMinute ~/ 60).toString().padLeft(2, '0')}:${(endMinute % 60).toString().padLeft(2, '0')}';
    return '$weekdays $start-$end';
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    TaskModel? existingTask,
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }

    final taskId = existingTask?.id ?? ref.read(uuidProvider).v4();

    final result = await showModalBottomSheet<TaskModel>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return TaskEditorSheet(taskId: taskId, existingTask: existingTask);
      },
    );

    if (result == null) {
      return;
    }

    await ref.read(firestoreServiceProvider).upsertTask(user.uid, result);
  }
}
