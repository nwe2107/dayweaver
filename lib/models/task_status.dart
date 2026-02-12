enum TaskStatus { todo, done }

extension TaskStatusX on TaskStatus {
  static TaskStatus fromName(String? value) {
    return TaskStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => TaskStatus.todo,
    );
  }
}
