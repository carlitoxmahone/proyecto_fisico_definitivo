enum ExerciseSetStatus { pending, recorded, completed }

class ExerciseSetLog {
  const ExerciseSetLog({
    required this.kg,
    required this.reps,
    this.number = 1,
    this.rir,
    this.notes = '',
    this.explicitStatus,
  });

  final String kg;
  final String reps;
  final int number;
  final int? rir;
  final String notes;
  final ExerciseSetStatus? explicitStatus;

  double? get weightKg {
    final value = double.tryParse(kg.trim().replaceAll(',', '.'));
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  int? get repetitions {
    final value = int.tryParse(reps.trim());
    return value != null && value >= 0 ? value : null;
  }

  bool get hasWeightAndReps => weightKg != null && (repetitions ?? 0) > 0;

  bool get hasData => kg.trim().isNotEmpty || reps.trim().isNotEmpty;

  ExerciseSetStatus get status =>
      explicitStatus ??
      (hasData ? ExerciseSetStatus.recorded : ExerciseSetStatus.pending);

  Map<String, dynamic> toJson() => {
    'number': number,
    'kg': kg,
    'reps': reps,
    'rir': rir,
    'notes': notes,
    'status': status.name,
  };

  factory ExerciseSetLog.fromJson(
    Map<String, dynamic> json, {
    int number = 1,
  }) => ExerciseSetLog(
    number: json['number'] as int? ?? number,
    kg: json['kg']?.toString() ?? '',
    reps: json['reps']?.toString() ?? '',
    rir: json['rir'] as int?,
    notes: json['notes'] as String? ?? '',
    explicitStatus: ExerciseSetStatus.values.asNameMap()[json['status']],
  );
}
