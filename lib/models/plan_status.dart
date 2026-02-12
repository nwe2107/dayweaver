enum PlanStatus { proposed, confirmed, rejected }

extension PlanStatusX on PlanStatus {
  static PlanStatus fromName(String? value) {
    return PlanStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => PlanStatus.proposed,
    );
  }
}
