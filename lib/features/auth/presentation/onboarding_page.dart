import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../models/app_settings.dart';
import '../../../state/providers.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  String? _selectedCalendarId;
  int _startHour = 8;
  int _endHour = 22;
  bool _saving = false;
  bool _hasSeededInitialValues = false;

  @override
  Widget build(BuildContext context) {
    final permissionAsync = ref.watch(calendarPermissionProvider);
    final calendarsAsync = ref.watch(writableCalendarsProvider);
    final settingsAsync = ref.watch(settingsProvider);

    final settings = settingsAsync.value;
    if (!_hasSeededInitialValues && settings != null) {
      _hasSeededInitialValues = true;
      _selectedCalendarId = settings.targetCalendarId;
      _startHour = settings.workDayStartHour;
      _endHour = settings.workDayEndHour;
    }

    final permission = permissionAsync.value ?? CalendarPermissionStatus.denied;
    final hasReadPermission = permission == CalendarPermissionStatus.granted;

    final calendars = calendarsAsync.value ?? const <Calendar>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Onboarding')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'DayWeaver needs calendar access to read busy events and write '
            'assistant work blocks.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '1) Calendar permission',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text('Current status: ${permission.name}'),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: _requestCalendarPermission,
                    child: const Text('Grant calendar permission'),
                  ),
                  if (permission == CalendarPermissionStatus.denied ||
                      permission == CalendarPermissionStatus.restricted)
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(calendarServiceProvider)
                            .openAppSettings();
                      },
                      child: const Text('Open system settings'),
                    ),
                  if (permission == CalendarPermissionStatus.writeOnly)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Write-only access is not enough for planning. '
                        'Please allow full access.',
                      ),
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
                    '2) Target calendar',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: hasReadPermission
                        ? _createDedicatedCalendar
                        : null,
                    child: const Text('Try creating DayWeaver calendar'),
                  ),
                  const SizedBox(height: 8),
                  if (calendarsAsync.isLoading)
                    const CircularProgressIndicator()
                  else if (!hasReadPermission)
                    const Text('Grant permission first to load calendars.')
                  else if (calendars.isEmpty)
                    const Text('No writable calendars found on this device.')
                  else
                    DropdownButtonFormField<String>(
                      initialValue:
                          calendars.any(
                            (calendar) => calendar.id == _selectedCalendarId,
                          )
                          ? _selectedCalendarId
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
                          _selectedCalendarId = value;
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
                    '3) Work hours',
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
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: const Text('Finish onboarding'),
          ),
        ],
      ),
    );
  }

  List<DropdownMenuItem<int>> _hourItems() {
    return List<DropdownMenuItem<int>>.generate(24, (hour) {
      final label = '${hour.toString().padLeft(2, '0')}:00';
      return DropdownMenuItem<int>(value: hour, child: Text(label));
    });
  }

  Future<void> _requestCalendarPermission() async {
    final status = await ref.read(calendarServiceProvider).requestPermissions();
    ref.invalidate(calendarPermissionProvider);
    ref.invalidate(writableCalendarsProvider);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Permission status: ${status.name}')),
    );
  }

  Future<void> _createDedicatedCalendar() async {
    final calendarId = await ref
        .read(calendarServiceProvider)
        .ensureDayWeaverCalendar();
    ref.invalidate(writableCalendarsProvider);

    if (!mounted) {
      return;
    }

    if (calendarId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not create DayWeaver calendar. Select one manually.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _selectedCalendarId = calendarId;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('DayWeaver calendar is ready.')),
    );
  }

  Future<void> _save() async {
    if (_selectedCalendarId == null || _selectedCalendarId!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a target calendar first.')),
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

    final user = ref.read(currentUserProvider);
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign-in is not ready yet.')),
      );
      return;
    }

    setState(() {
      _saving = true;
    });

    final settings = AppSettings(
      targetCalendarId: _selectedCalendarId!,
      workDayStartHour: _startHour,
      workDayEndHour: _endHour,
      updatedAt: DateTime.now(),
    );

    await ref.read(firestoreServiceProvider).saveSettings(user.uid, settings);
    ref.invalidate(settingsProvider);

    if (!mounted) {
      return;
    }

    setState(() {
      _saving = false;
    });

    context.go('/home');
  }
}
