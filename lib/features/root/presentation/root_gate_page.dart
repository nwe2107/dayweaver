import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/providers.dart';
import '../../auth/presentation/onboarding_page.dart';
import '../../home/presentation/home_page.dart';

class RootGatePage extends ConsumerWidget {
  const RootGatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(authBootstrapProvider);

    return bootstrap.when(
      loading: () => const _GateScaffold(
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stackTrace) => _GateScaffold(
        child: _ErrorMessage(
          title: 'Initialization failed',
          message: error.toString(),
        ),
      ),
      data: (_) {
        final user = ref.watch(currentUserProvider);
        if (user == null) {
          return const _GateScaffold(
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final permissionAsync = ref.watch(calendarPermissionProvider);
        final settingsAsync = ref.watch(settingsProvider);

        if (permissionAsync.isLoading || settingsAsync.isLoading) {
          return const _GateScaffold(
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (permissionAsync.hasError) {
          return _GateScaffold(
            child: _ErrorMessage(
              title: 'Calendar permission check failed',
              message: permissionAsync.error.toString(),
            ),
          );
        }

        if (settingsAsync.hasError) {
          return _GateScaffold(
            child: _ErrorMessage(
              title: 'Settings load failed',
              message: settingsAsync.error.toString(),
            ),
          );
        }

        final permission =
            permissionAsync.value ?? CalendarPermissionStatus.denied;
        final settings = settingsAsync.value;

        final needsOnboarding =
            permission != CalendarPermissionStatus.granted ||
            settings == null ||
            settings.targetCalendarId.trim().isEmpty;

        if (needsOnboarding) {
          return const OnboardingPage();
        }

        return const HomePage();
      },
    );
  }
}

class _GateScaffold extends StatelessWidget {
  const _GateScaffold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DayWeaver')),
      body: child,
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(message),
        ],
      ),
    );
  }
}
