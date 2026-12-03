import 'package:flutter/material.dart';

import '../models/exercise_performance_log.dart';
import '../models/exercise_set_log.dart';
import '../models/saved_workout_summary.dart';
import '../services/exercise_progress.dart';

class ExerciseHistoryScreen extends StatelessWidget {
  const ExerciseHistoryScreen({
    super.key,
    required this.history,
    this.initialExercise,
  });

  final List<SavedWorkoutSummary> history;
  final ExercisePerformanceLog? initialExercise;

  @override
  Widget build(BuildContext context) {
    final exercise = initialExercise;
    if (exercise != null) {
      final entries = ExerciseProgress.historyFor(history, exercise);
      return Scaffold(
        appBar: AppBar(title: Text(exercise.exerciseName)),
        body: _HistoryList(
          children: [
            if (entries.isEmpty)
              const Text('Aún no hay series registradas para este ejercicio.'),
            for (final (index, entry) in entries.indexed)
              Card(
                child: ListTile(
                  title: Text(entry.session.workoutName),
                  subtitle: Text(
                    [
                      entry.session.savedAtText,
                      for (final set in entry.sets) workoutSetText(set),
                      if (index + 1 < entries.length)
                        _comparison(
                          ExerciseProgress.compare(
                            entry.sets,
                            entries[index + 1].sets,
                          ),
                        ),
                    ].join('\n'),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final exercises = <String, ExercisePerformanceLog>{};
    for (final session in history) {
      for (final record in session.performanceLogs) {
        if (record.sets.any(
          (set) => set.status != ExerciseSetStatus.pending && set.hasData,
        )) {
          exercises.putIfAbsent(
            record.exerciseId ?? record.normalizedName,
            () => record,
          );
        }
      }
    }
    final ordered = exercises.values.toList()
      ..sort((a, b) => a.normalizedName.compareTo(b.normalizedName));
    return Scaffold(
      appBar: AppBar(title: const Text('Historial por ejercicio')),
      body: _HistoryList(
        children: [
          if (ordered.isEmpty)
            const Text('Aún no hay ejercicios con series registradas.'),
          for (final record in ordered)
            Card(
              child: ListTile(
                title: Text(record.exerciseName),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ExerciseHistoryScreen(
                      history: history,
                      initialExercise: record,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _comparison(ExerciseChange change) => switch (change) {
    ExerciseChange.improved => 'Mejora en los kg o repeticiones registrados.',
    ExerciseChange.maintained =>
      'Mantenimiento de los kg y repeticiones registrados.',
    ExerciseChange.declined => 'Descenso en los kg o repeticiones registrados.',
    ExerciseChange.mixed => 'Cambios mixtos en kg o repeticiones.',
    ExerciseChange.incomparable => 'Series o datos distintos para comparar.',
  };
}

String workoutSetText(ExerciseSetLog set, {bool showStatus = false}) {
  final status = switch (set.status) {
    ExerciseSetStatus.pending => 'Pendiente',
    ExerciseSetStatus.recorded => 'Registrada',
    ExerciseSetStatus.completed => 'Completada',
  };
  return [
    'Serie ${set.number}',
    if (set.kg.isNotEmpty) '${set.kg} kg',
    if (set.reps.isNotEmpty) '${set.reps} reps',
    if (set.rir case final rir?) 'RIR $rir',
    if (showStatus) status,
    if (set.notes.isNotEmpty) set.notes,
  ].join(' · ');
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 820),
      child: ListView(padding: const EdgeInsets.all(20), children: children),
    ),
  );
}
