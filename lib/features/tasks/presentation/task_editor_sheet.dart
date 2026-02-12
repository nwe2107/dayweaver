import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../models/task_availability.dart';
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
  static const List<int> _weekdayOrder = [7, 1, 2, 3, 4, 5, 6];
  static const Map<int, String> _weekdayLabel = {
    1: 'Mon',
    2: 'Tue',
    3: 'Wed',
    4: 'Thu',
    5: 'Fri',
    6: 'Sat',
    7: 'Sun',
  };

  late final TextEditingController _titleController;
  late final TextEditingController _estimateController;

  DateTime? _dueAt;
  int _priority = 2;

  bool _availabilityEnabled = false;
  Set<int> _allowedWeekdays = SplayTreeSet<int>.from(_weekdayOrder);
  int _startMinute = 8 * 60;
  int _endMinute = 15 * 60;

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

    final availability = existing?.availability;
    if (availability != null) {
      _availabilityEnabled = availability.enabled;
      _allowedWeekdays = SplayTreeSet<int>.from(availability.allowedWeekdays);
      _startMinute = availability.startMinute;
      _endMinute = availability.endMinute;
    }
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _availabilityEnabled,
                      title: const Text('Time restrictions'),
                      subtitle: const Text(
                        'Only schedule this task on selected days and hours.',
                      ),
                      onChanged: (value) {
                        setState(() {
                          _availabilityEnabled = value;
                        });
                      },
                    ),
                    if (_availabilityEnabled) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Allowed weekdays',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final weekday in _weekdayOrder)
                            FilterChip(
                              label: Text(_weekdayLabel[weekday]!),
                              selected: _allowedWeekdays.contains(weekday),
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _allowedWeekdays.add(weekday);
                                  } else {
                                    _allowedWeekdays.remove(weekday);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Allowed time window',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _pickMinute(
                                initialMinute: _startMinute,
                                onSelected: (minute) {
                                  setState(() {
                                    _startMinute = minute.clamp(0, 24 * 60 - 2);
                                    if (_endMinute <= _startMinute) {
                                      _endMinute = (_startMinute + 30).clamp(
                                        _startMinute + 1,
                                        24 * 60 - 1,
                                      );
                                    }
                                  });
                                },
                              ),
                              child: Text(
                                'Start ${_formatMinute(_startMinute)}',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _pickMinute(
                                initialMinute: _endMinute,
                                onSelected: (minute) {
                                  setState(() {
                                    _endMinute = minute.clamp(1, 24 * 60 - 1);
                                  });
                                },
                              ),
                              child: Text('End ${_formatMinute(_endMinute)}'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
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

  Future<void> _pickMinute({
    required int initialMinute,
    required void Function(int minute) onSelected,
  }) async {
    final initial = TimeOfDay(
      hour: initialMinute ~/ 60,
      minute: initialMinute % 60,
    );

    final picked = await showTimePicker(context: context, initialTime: initial);
    if (!mounted || picked == null) {
      return;
    }

    onSelected(picked.hour * 60 + picked.minute);
  }

  String _formatMinute(int minute) {
    final hour = (minute ~/ 60).toString().padLeft(2, '0');
    final mins = (minute % 60).toString().padLeft(2, '0');
    return '$hour:$mins';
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

    if (_availabilityEnabled && _allowedWeekdays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one allowed weekday.')),
      );
      return;
    }

    if (_availabilityEnabled && _endMinute <= _startMinute) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Allowed end time must be after start time.'),
        ),
      );
      return;
    }

    final now = DateTime.now();
    final existing = widget.existingTask;

    final availability = _availabilityEnabled
        ? TaskAvailability(
            enabled: true,
            allowedWeekdays: _allowedWeekdays.toList(growable: false),
            startMinute: _startMinute,
            endMinute: _endMinute,
          ).normalized
        : const TaskAvailability.disabled();

    final task = TaskModel(
      id: widget.taskId,
      title: title,
      dueAt: _dueAt,
      estimateMinutes: estimateMinutes.clamp(1, 24 * 60),
      priority: _priority.clamp(1, 3),
      status: existing?.status ?? TaskStatus.todo,
      availability: availability,
      scheduledEventIds: existing?.scheduledEventIds ?? const <String>[],
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.of(context).pop(task);
  }
}
