import 'package:cloud_firestore/cloud_firestore.dart';

import 'task_availability.dart';
import 'task_status.dart';

class TaskModel {
  const TaskModel({
    required this.id,
    required this.title,
    required this.dueAt,
    required this.estimateMinutes,
    required this.priority,
    required this.status,
    required this.availability,
    required this.scheduledEventIds,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final DateTime? dueAt;
  final int estimateMinutes;
  final int priority;
  final TaskStatus status;
  final TaskAvailability availability;
  final List<String> scheduledEventIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory TaskModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final now = DateTime.now();

    return TaskModel(
      id: doc.id,
      title: (data['title'] as String? ?? '').trim(),
      dueAt: _readNullableDate(data['dueAt']),
      estimateMinutes: (data['estimateMinutes'] as num?)?.toInt() ?? 30,
      priority: (data['priority'] as num?)?.toInt() ?? 1,
      status: TaskStatusX.fromName(data['status'] as String?),
      availability: TaskAvailability.fromMap(
        (data['availability'] as Map?)?.cast<String, dynamic>(),
      ),
      scheduledEventIds: _readStringList(data['scheduledEventIds']),
      createdAt: _readDate(data['createdAt'], fallback: now),
      updatedAt: _readDate(data['updatedAt'], fallback: now),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'title': title,
      'dueAt': dueAt == null ? null : Timestamp.fromDate(dueAt!),
      'estimateMinutes': estimateMinutes,
      'priority': priority,
      'status': status.name,
      'availability': availability.toMap(),
      'scheduledEventIds': scheduledEventIds,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  TaskModel copyWith({
    String? id,
    String? title,
    DateTime? dueAt,
    bool clearDueAt = false,
    int? estimateMinutes,
    int? priority,
    TaskStatus? status,
    TaskAvailability? availability,
    List<String>? scheduledEventIds,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskModel(
      id: id ?? this.id,
      title: title ?? this.title,
      dueAt: clearDueAt ? null : dueAt ?? this.dueAt,
      estimateMinutes: estimateMinutes ?? this.estimateMinutes,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      availability: availability ?? this.availability,
      scheduledEventIds: scheduledEventIds ?? this.scheduledEventIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime _readDate(dynamic value, {required DateTime fallback}) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return fallback;
  }

  static DateTime? _readNullableDate(dynamic value) {
    if (value == null) {
      return null;
    }
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  static List<String> _readStringList(dynamic value) {
    if (value is! List) {
      return const [];
    }
    return value.whereType<String>().toList(growable: false);
  }
}
