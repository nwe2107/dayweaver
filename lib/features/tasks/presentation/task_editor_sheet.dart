import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../models/task_model.dart';
import '../../../models/task_status.dart';

class TaskEditorSheet extends StatefulWidget {
  const TaskEditorSheet({super.key, required this.taskId, this.existingTask});

  final String taskId;
  final TaskModel? existingTask;

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _estimateController;

  DateTime? _dueAt;
  int _priority = 2;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTask;

    _titleController = TextEditingController(text: existing?.title ?? '');
    _estimateController = TextEditingController(
      text: (existing?.estimateMinutes ?? 30).toString(),
    );
    _dueAt = existing?.dueAt;
    _priority = existing?.priority ?? 2;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _estimateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingTask != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isEditing ? 'Edit task' : 'New task',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _estimateController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Estimate minutes',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _priority,
              decoration: const InputDecoration(
                labelText: 'Priority',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 - Low')),
                DropdownMenuItem(value: 2, child: Text('2 - Medium')),
                DropdownMenuItem(value: 3, child: Text('3 - High')),
              ],
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _priority = value;
                });
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _dueAt == null
                        ? 'No due date'
                        : DateFormat.yMMMd().add_Hm().format(_dueAt!),
                  ),
                ),
                TextButton(
                  onPressed: _pickDueDate,
                  child: const Text('Set due date'),
                ),
                if (_dueAt != null)
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _dueAt = null;
                      });
                    },
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear date',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submit,
                  child: Text(isEditing ? 'Save' : 'Create'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 3650)),
    );

    if (!mounted || date == null) {
      return;
    }

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt ?? now),
    );

    if (!mounted || time == null) {
      return;
    }

    setState(() {
      _dueAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _submit() {
    final title = _titleController.text.trim();
    final estimateMinutes = int.tryParse(_estimateController.text.trim()) ?? 30;

    if (title.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Task title is required.')));
      return;
    }

    final now = DateTime.now();
    final existing = widget.existingTask;

    final task = TaskModel(
      id: widget.taskId,
      title: title,
      dueAt: _dueAt,
      estimateMinutes: estimateMinutes.clamp(1, 24 * 60),
      priority: _priority.clamp(1, 3),
      status: existing?.status ?? TaskStatus.todo,
      scheduledEventIds: existing?.scheduledEventIds ?? const <String>[],
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.of(context).pop(task);
  }
}
