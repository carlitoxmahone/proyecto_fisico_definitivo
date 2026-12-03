import 'exercise_performance_log.dart';
import 'imported_workout_routine.dart';

class ImportedWorkoutDraft {
  const ImportedWorkoutDraft({
    required this.sessionId,
    required this.day,
    required this.exercises,
    required this.notes,
  });

  final String sessionId;
  final PlannedWorkoutDay day;
  final List<ExercisePerformanceLog> exercises;
  final String notes;

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'day': day.toJson(),
    'exercises': exercises.map((exercise) => exercise.toJson()).toList(),
    'notes': notes,
  };

  factory ImportedWorkoutDraft.fromJson(Map<String, dynamic> json) =>
      ImportedWorkoutDraft(
        sessionId: json['sessionId'] as String,
        day: PlannedWorkoutDay.fromJson(json['day'] as Map<String, dynamic>),
        exercises: (json['exercises'] as List)
            .cast<Map<String, dynamic>>()
            .map(ExercisePerformanceLog.fromJson)
            .toList(),
        notes: json['notes'] as String,
      );
}
