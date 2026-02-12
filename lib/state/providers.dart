import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/plan_model.dart';
import '../models/task_model.dart';
import '../services/auth_service.dart';
import '../services/calendar_service.dart';
import '../services/firestore_service.dart';
import '../services/planning_service.dart';
import 'plan_controller.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final uuidProvider = Provider<Uuid>((ref) => const Uuid());

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(ref.watch(firebaseAuthProvider));
});

final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  return FirestoreService(ref.watch(firestoreProvider));
});

final calendarServiceProvider = Provider<CalendarService>((ref) {
  return CalendarService();
});

final planningServiceProvider = Provider<PlanningService>((ref) {
  return PlanningService();
});

final authBootstrapProvider = FutureProvider<void>((ref) async {
  await ref.watch(authServiceProvider).signInAnonymouslyIfNeeded();
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges();
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateProvider).value ??
      ref.watch(authServiceProvider).currentUser;
});

final tasksProvider = StreamProvider<List<TaskModel>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return const Stream.empty();
  }

  return ref.watch(firestoreServiceProvider).watchTasks(user.uid);
});

final settingsProvider = StreamProvider<AppSettings?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return const Stream.empty();
  }

  return ref.watch(firestoreServiceProvider).watchSettings(user.uid);
});

final latestPlanProvider = StreamProvider<PlanModel?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return const Stream.empty();
  }

  return ref.watch(firestoreServiceProvider).watchLatestPlan(user.uid);
});

final calendarPermissionProvider = FutureProvider<CalendarPermissionStatus>((
  ref,
) {
  return ref.watch(calendarServiceProvider).hasPermissions();
});

final writableCalendarsProvider = FutureProvider<List<Calendar>>((ref) async {
  final status = await ref.watch(calendarPermissionProvider.future);
  if (status != CalendarPermissionStatus.granted &&
      status != CalendarPermissionStatus.writeOnly) {
    return const [];
  }

  return ref.watch(calendarServiceProvider).listWritableCalendars();
});

final planHorizonDaysProvider = StateProvider<int>((ref) => 1);

final planControllerProvider =
    StateNotifierProvider<PlanController, AsyncValue<PlanModel?>>((ref) {
      return PlanController(ref);
    });
