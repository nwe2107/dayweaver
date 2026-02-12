import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/onboarding_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/planning/presentation/plan_preview_page.dart';
import '../features/review/presentation/daily_review_page.dart';
import '../features/root/presentation/root_gate_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/tasks/presentation/tasks_page.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const RootGatePage()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(path: '/home', builder: (context, state) => const HomePage()),
      GoRoute(path: '/tasks', builder: (context, state) => const TasksPage()),
      GoRoute(
        path: '/review',
        builder: (context, state) => const DailyReviewPage(),
      ),
      GoRoute(
        path: '/plan',
        builder: (context, state) => const PlanPreviewPage(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
    ],
  );
});
