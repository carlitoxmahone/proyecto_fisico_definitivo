import '../models/exercise_performance_log.dart';
import '../models/exercise_set_log.dart';
import '../models/saved_workout_summary.dart';

enum ExerciseChange { improved, maintained, declined, mixed, incomparable }

class ExerciseSessionEntry {
  const ExerciseSessionEntry(this.session, this.sets);

  final SavedWorkoutSummary session;
  final List<ExerciseSetLog> sets;
}

class ExerciseProgress {
  static List<ExerciseSessionEntry> historyFor(
    Iterable<SavedWorkoutSummary> history,
    ExercisePerformanceLog exercise,
  ) {
    final entries = <ExerciseSessionEntry>[];
    for (final session in history) {
      final sets = [
        for (final record in session.performanceLogs)
          if (record.matches(exercise))
            ...record.sets.where(
              (set) => set.status != ExerciseSetStatus.pending && set.hasData,
            ),
      ];
      if (sets.isNotEmpty) entries.add(ExerciseSessionEntry(session, sets));
    }
    return entries;
  }

  static ExerciseChange compare(
    List<ExerciseSetLog> current,
    List<ExerciseSetLog> previous,
  ) {
    if (current.isEmpty ||
        current.length != previous.length ||
        current.map((set) => set.number).toSet().length != current.length ||
        previous.map((set) => set.number).toSet().length != previous.length) {
      return ExerciseChange.incomparable;
    }
    final previousByNumber = {for (final set in previous) set.number: set};
    var increased = false;
    var decreased = false;
    for (final actual in current) {
      final prior = previousByNumber[actual.number];
      final kg = actual.weightKg;
      final priorKg = prior?.weightKg;
      final reps = actual.repetitions;
      final priorReps = prior?.repetitions;
      if (kg == null || priorKg == null || reps == null || priorReps == null) {
        return ExerciseChange.incomparable;
      }
      increased |= kg > priorKg || reps > priorReps;
      decreased |= kg < priorKg || reps < priorReps;
    }
    if (increased && decreased) return ExerciseChange.mixed;
    if (increased) return ExerciseChange.improved;
    if (decreased) return ExerciseChange.declined;
    return ExerciseChange.maintained;
  }
}
