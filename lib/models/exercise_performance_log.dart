import 'exercise_set_log.dart';

class ExercisePerformanceLog {
  const ExercisePerformanceLog({
    required this.exerciseName,
    required this.sets,
    this.exerciseId,
    this.order = 1,
    this.originalExerciseName,
  });

  final String exerciseName;
  final String? exerciseId;
  final int order;
  final String? originalExerciseName;
  final List<ExerciseSetLog> sets;

  bool get hasData => sets.any((set) => set.hasData);

  String get normalizedName =>
      exerciseName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  bool matches(ExercisePerformanceLog other) =>
      exerciseId != null && other.exerciseId != null
      ? exerciseId == other.exerciseId
      : normalizedName == other.normalizedName;

  Map<String, dynamic> toJson() => {
    'exerciseName': exerciseName,
    'exerciseId': exerciseId,
    'order': order,
    'originalExerciseName': originalExerciseName,
    'sets': sets.map((set) => set.toJson()).toList(),
  };

  factory ExercisePerformanceLog.fromJson(
    Map<String, dynamic> json, {
    int order = 1,
  }) {
    final sets = (json['sets'] as List? ?? []).cast<Map<String, dynamic>>();
    return ExercisePerformanceLog(
      exerciseName: json['exerciseName'] as String? ?? '',
      exerciseId: json['exerciseId'] as String?,
      order: json['order'] as int? ?? order,
      originalExerciseName: json['originalExerciseName'] as String?,
      sets: [
        for (final (index, set) in sets.indexed)
          ExerciseSetLog.fromJson(set, number: index + 1),
      ],
    );
  }
}
