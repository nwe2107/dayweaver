import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart';

import '../models/app_settings.dart';
import '../models/plan_model.dart';
import '../models/task_model.dart';
import '../models/task_status.dart';

class FirestoreService {
  FirestoreService(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _tasksRef(String uid) {
    return _firestore.collection('users').doc(uid).collection('tasks');
  }

  CollectionReference<Map<String, dynamic>> _plansRef(String uid) {
    return _firestore.collection('users').doc(uid).collection('plans');
  }

  DocumentReference<Map<String, dynamic>> _settingsRef(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('settings')
        .doc('preferences');
  }

  /// Streams user tasks from Firestore; UI applies feature-specific sorting.
  Stream<List<TaskModel>> watchTasks(String uid) {
    return _tasksRef(uid)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(TaskModel.fromFirestore).toList());
  }

  /// Persists a task with light server-side-friendly normalization.
  Future<void> upsertTask(String uid, TaskModel task) async {
    final now = DateTime.now();
    final sanitized = task.copyWith(
      title: task.title.trim(),
      estimateMinutes: math.max(1, task.estimateMinutes),
      priority: task.priority.clamp(1, 3),
      updatedAt: now,
    );

    await _tasksRef(
      uid,
    ).doc(task.id).set(sanitized.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deleteTask(String uid, String taskId) {
    return _tasksRef(uid).doc(taskId).delete();
  }

  Future<void> setTaskStatus(String uid, String taskId, TaskStatus status) {
    return _tasksRef(uid).doc(taskId).update({
      'status': status.name,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Stream<AppSettings?> watchSettings(String uid) {
    return _settingsRef(uid).snapshots().map((snapshot) {
      if (!snapshot.exists || snapshot.data() == null) {
        return null;
      }
      return AppSettings.fromMap(snapshot.data()!);
    });
  }

  Future<void> saveSettings(String uid, AppSettings settings) {
    return _settingsRef(uid).set(
      settings.copyWith(updatedAt: DateTime.now()).toFirestore(),
      SetOptions(merge: true),
    );
  }

  Stream<PlanModel?> watchLatestPlan(String uid) {
    return _plansRef(uid)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(PlanModel.fromFirestore).firstOrNull,
        );
  }

  /// Stores the latest generated plan as the source of truth for preview/sync.
  Future<PlanModel> createPlan(String uid, PlanModel plan) async {
    final ref = plan.id.trim().isEmpty
        ? _plansRef(uid).doc()
        : _plansRef(uid).doc(plan.id);

    final planWithId = plan.copyWith(id: ref.id);
    await ref.set(planWithId.toFirestore());
    return planWithId;
  }

  Future<void> updatePlan(String uid, PlanModel plan) {
    return _plansRef(
      uid,
    ).doc(plan.id).set(plan.toFirestore(), SetOptions(merge: true));
  }

  /// Merges new calendar event IDs without losing existing mappings.
  Future<void> appendTaskEventIds(
    String uid,
    String taskId,
    List<String> eventIds,
  ) async {
    if (eventIds.isEmpty) {
      return;
    }

    final taskRef = _tasksRef(uid).doc(taskId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(taskRef);
      if (!snapshot.exists) {
        return;
      }

      final data = snapshot.data() ?? <String, dynamic>{};
      final current = ((data['scheduledEventIds'] as List?) ?? const [])
          .whereType<String>()
          .toSet();
      current.addAll(eventIds);

      transaction.update(taskRef, {
        'scheduledEventIds': current.toList(growable: false),
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });
    });
  }
}
