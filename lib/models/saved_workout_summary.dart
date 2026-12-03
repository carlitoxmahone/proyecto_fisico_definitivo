import 'dart:math';

import 'exercise_performance_log.dart';

class SavedWorkoutSummary {
  const SavedWorkoutSummary({
    required this.workoutName,
    required this.feeling,
    required this.difficulty,
    required this.cardioCompleted,
    required this.replacedExercisesCount,
    required this.registeredPerformanceCount,
    required this.hasPain,
    required this.savedAtText,
    this.savedAtIso,
    this.sessionId,
    this.routineId,
    this.dayId,
    this.painNote = '',
    this.notes = '',
    this.performanceLogs = const [],
    this.workoutType = 'guiado',
    this.registeredExerciseCount = 0,
    this.registeredSetCount = 0,
  });

  final String workoutName;
  final String feeling;
  final int difficulty;
  final bool cardioCompleted;
  final int replacedExercisesCount;
  final int registeredPerformanceCount;
  final bool hasPain;
  final String savedAtText;
  final String? savedAtIso;
  final String? sessionId;
  final String? routineId;
  final String? dayId;
  final String painNote;
  final String notes;
  final List<ExercisePerformanceLog> performanceLogs;
  final String workoutType;

  static String newSessionId() {
    final random = Random.secure();
    final entropy = List.generate(
      4,
      (_) => random.nextInt(1 << 24).toRadixString(16).padLeft(6, '0'),
    ).join();
    return '${DateTime.now().microsecondsSinceEpoch}-$entropy';
  }

  final int registeredExerciseCount;
  final int registeredSetCount;

  bool get isFreeWorkout => workoutType == 'libre';

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': 1,
      'sessionId': sessionId,
      'routineId': routineId,
      'dayId': dayId,
      'painNote': painNote,
      'notes': notes,
      'performanceLogs': performanceLogs.map((item) => item.toJson()).toList(),
      'workoutName': workoutName,
      'feeling': feeling,
      'difficulty': difficulty,
      'cardioCompleted': cardioCompleted,
      'replacedExercisesCount': replacedExercisesCount,
      'registeredPerformanceCount': registeredPerformanceCount,
      'hasPain': hasPain,
      'savedAtText': savedAtText,
      'savedAtIso': savedAtIso,
      'workoutType': workoutType,
      'registeredExerciseCount': registeredExerciseCount,
      'registeredSetCount': registeredSetCount,
    };
  }

  factory SavedWorkoutSummary.fromJson(Map<String, dynamic> json) {
    final exercises = (json['performanceLogs'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    return SavedWorkoutSummary(
      sessionId: json['sessionId'] as String?,
      routineId: json['routineId'] as String?,
      dayId: json['dayId'] as String?,
      painNote: json['painNote'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      performanceLogs: [
        for (final (index, exercise) in exercises.indexed)
          ExercisePerformanceLog.fromJson(exercise, order: index + 1),
      ],
      workoutName: json['workoutName'] as String? ?? '',
      feeling: json['feeling'] as String? ?? '',
      difficulty: json['difficulty'] as int? ?? 0,
      cardioCompleted: json['cardioCompleted'] as bool? ?? false,
      replacedExercisesCount: json['replacedExercisesCount'] as int? ?? 0,
      registeredPerformanceCount:
          json['registeredPerformanceCount'] as int? ?? 0,
      hasPain: json['hasPain'] as bool? ?? false,
      savedAtText: json['savedAtText'] as String? ?? '',
      savedAtIso: json['savedAtIso'] as String?,
      workoutType: json['workoutType'] as String? ?? 'guiado',
      registeredExerciseCount: json['registeredExerciseCount'] as int? ?? 0,
      registeredSetCount: json['registeredSetCount'] as int? ?? 0,
    );
  }
}
