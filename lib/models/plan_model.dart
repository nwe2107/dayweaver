import 'package:cloud_firestore/cloud_firestore.dart';

import 'plan_block.dart';
import 'plan_status.dart';

class PlanModel {
  const PlanModel({
    required this.id,
    required this.rangeStart,
    required this.rangeEnd,
    required this.createdAt,
    required this.status,
    required this.blocks,
    required this.unscheduledTaskIds,
    required this.unscheduledReasons,
    required this.explanation,
    required this.inputsSnapshot,
    required this.taskTitles,
  });

  final String id;
  final DateTime rangeStart;
  final DateTime rangeEnd;
  final DateTime createdAt;
  final PlanStatus status;
  final List<PlanBlock> blocks;
  final List<String> unscheduledTaskIds;
  final Map<String, String> unscheduledReasons;
  final String explanation;
  final Map<String, dynamic> inputsSnapshot;
  final Map<String, String> taskTitles;

  factory PlanModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};

    final rawBlocks = (data['blocks'] as List?) ?? const [];
    final rawTaskTitles = (data['taskTitles'] as Map?) ?? const {};

    return PlanModel(
      id: doc.id,
      rangeStart: _readDate(data['rangeStart']),
      rangeEnd: _readDate(data['rangeEnd']),
      createdAt: _readDate(data['createdAt']),
      status: PlanStatusX.fromName(data['status'] as String?),
      blocks: rawBlocks
          .whereType<Map>()
          .map((raw) => PlanBlock.fromMap(raw.cast<String, dynamic>()))
          .toList(growable: false),
      unscheduledTaskIds: ((data['unscheduledTaskIds'] as List?) ?? const [])
          .whereType<String>()
          .toList(growable: false),
      unscheduledReasons: _normalizeStringMap(data['unscheduledReasons']),
      explanation: data['explanation'] as String? ?? '',
      inputsSnapshot: _normalizeSnapshot(data['inputsSnapshot']),
      taskTitles: rawTaskTitles.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      ),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'rangeStart': Timestamp.fromDate(rangeStart),
      'rangeEnd': Timestamp.fromDate(rangeEnd),
      'createdAt': Timestamp.fromDate(createdAt),
      'status': status.name,
      'blocks': blocks.map((block) => block.toMap()).toList(growable: false),
      'unscheduledTaskIds': unscheduledTaskIds,
      'unscheduledReasons': unscheduledReasons,
      'explanation': explanation,
      'inputsSnapshot': inputsSnapshot,
      'taskTitles': taskTitles,
    };
  }

  PlanModel copyWith({
    String? id,
    DateTime? rangeStart,
    DateTime? rangeEnd,
    DateTime? createdAt,
    PlanStatus? status,
    List<PlanBlock>? blocks,
    List<String>? unscheduledTaskIds,
    Map<String, String>? unscheduledReasons,
    String? explanation,
    Map<String, dynamic>? inputsSnapshot,
    Map<String, String>? taskTitles,
  }) {
    return PlanModel(
      id: id ?? this.id,
      rangeStart: rangeStart ?? this.rangeStart,
      rangeEnd: rangeEnd ?? this.rangeEnd,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      blocks: blocks ?? this.blocks,
      unscheduledTaskIds: unscheduledTaskIds ?? this.unscheduledTaskIds,
      unscheduledReasons: unscheduledReasons ?? this.unscheduledReasons,
      explanation: explanation ?? this.explanation,
      inputsSnapshot: inputsSnapshot ?? this.inputsSnapshot,
      taskTitles: taskTitles ?? this.taskTitles,
    );
  }

  static DateTime _readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return DateTime.now();
  }

  static Map<String, dynamic> _normalizeSnapshot(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, mapValue) => MapEntry(key.toString(), mapValue));
    }
    return const <String, dynamic>{};
  }

  static Map<String, String> _normalizeStringMap(dynamic value) {
    if (value is Map<String, String>) {
      return value;
    }
    if (value is Map) {
      return value.map(
        (key, mapValue) => MapEntry(key.toString(), mapValue.toString()),
      );
    }
    return const <String, String>{};
  }
}
