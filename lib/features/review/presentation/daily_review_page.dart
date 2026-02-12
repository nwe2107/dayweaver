import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/task_status.dart';
import '../../../state/providers.dart';

class DailyReviewPage extends ConsumerWidget {
  const DailyReviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksAsync = ref.watch(tasksProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Daily review')),
      body: tasksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text(error.toString())),
        data: (tasks) {
          if (tasks.isEmpty) {
            return const Center(child: Text('No tasks to review yet.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: tasks.length,
            itemBuilder: (context, index) {
              final task = tasks[index];

              return CheckboxListTile(
                value: task.status == TaskStatus.done,
                onChanged: (isDone) async {
                  final user = ref.read(currentUserProvider);
                  if (user == null) {
                    return;
                  }

                  await ref
                      .read(firestoreServiceProvider)
                      .setTaskStatus(
                        user.uid,
                        task.id,
                        isDone == true ? TaskStatus.done : TaskStatus.todo,
                      );
                },
                title: Text(task.title),
                subtitle: Text(
                  task.dueAt == null
                      ? 'No due date'
                      : 'Due ${DateFormat.yMMMd().add_Hm().format(task.dueAt!)}',
                ),
              );
            },
          );
        },
      ),
    );
  }
}
