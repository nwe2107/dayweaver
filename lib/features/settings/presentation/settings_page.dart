import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/app_settings.dart';
import '../../../state/providers.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  String? _calendarId;
  int _startHour = 8;
  int _endHour = 22;

  bool _hasSeededInitialValues = false;

  @override
  Widget build(BuildContext context) {
    final permissionAsync = ref.watch(calendarPermissionProvider);
    final calendarsAsync = ref.watch(writableCalendarsProvider);
    final settingsAsync = ref.watch(settingsProvider);

    final settings = settingsAsync.value;
    if (!_hasSeededInitialValues && settings != null) {
      _hasSeededInitialValues = true;
      _calendarId = settings.targetCalendarId;
      _startHour = settings.workDayStartHour;
      _endHour = settings.workDayEndHour;
    }

    final permission = permissionAsync.value ?? CalendarPermissionStatus.denied;
    final calendars = calendarsAsync.value ?? const <Calendar>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Calendar permission',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text('Status: ${permission.name}'),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: () async {
                      await ref
                          .read(calendarServiceProvider)
                          .requestPermissions();
                      ref.invalidate(calendarPermissionProvider);
                      ref.invalidate(writableCalendarsProvider);
                    },
                    child: const Text('Request permission'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Target calendar',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  if (calendarsAsync.isLoading)
                    const CircularProgressIndicator()
                  else if (calendars.isEmpty)
                    const Text('No writable calendars available.')
                  else
                    DropdownButtonFormField<String>(
                      initialValue:
                          calendars.any(
                            (calendar) => calendar.id == _calendarId,
                          )
                          ? _calendarId
                          : null,
                      hint: const Text('Select calendar'),
                      items: [
                        for (final calendar in calendars)
                          DropdownMenuItem<String>(
                            value: calendar.id,
                            child: Text(calendar.name),
                          ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _calendarId = value;
                        });
                      },
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Work hours',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _startHour,
                          decoration: const InputDecoration(labelText: 'Start'),
                          items: _hourItems(),
                          onChanged: (value) {
                            if (value == null) {
                              return;
                            }
                            setState(() {
                              _startHour = value;
                              if (_endHour <= _startHour) {
                                _endHour = (_startHour + 1).clamp(1, 23);
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: _endHour,
                          decoration: const InputDecoration(labelText: 'End'),
                          items: _hourItems(),
                          onChanged: (value) {
                            if (value == null) {
                              return;
                            }
                            setState(() {
                              _endHour = value;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save settings'),
          ),
        ],
      ),
    );
  }

  List<DropdownMenuItem<int>> _hourItems() {
    return List<DropdownMenuItem<int>>.generate(24, (hour) {
      return DropdownMenuItem<int>(
        value: hour,
        child: Text('${hour.toString().padLeft(2, '0')}:00'),
      );
    });
  }

  Future<void> _save() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }

    if (_calendarId == null || _calendarId!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a target calendar.')),
      );
      return;
    }

    if (_startHour >= _endHour) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Work end hour must be after start hour.'),
        ),
      );
      return;
    }

    final settings = AppSettings(
      targetCalendarId: _calendarId!,
      workDayStartHour: _startHour,
      workDayEndHour: _endHour,
      updatedAt: DateTime.now(),
    );

    await ref.read(firestoreServiceProvider).saveSettings(user.uid, settings);
    ref.invalidate(settingsProvider);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Settings saved.')));
  }
}
