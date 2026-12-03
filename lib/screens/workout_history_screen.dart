import 'package:flutter/material.dart';

import '../models/saved_workout_summary.dart';
import '../services/local_storage_service.dart';
import '../widgets/section_title.dart';
import 'exercise_history_screen.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  late final Future<List<SavedWorkoutSummary>> _historyFuture;

  @override
  void initState() {
    super.initState();
    _historyFuture = LocalStorageService.getWorkoutHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de entrenamientos')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: FutureBuilder<List<SavedWorkoutSummary>>(
              future: _historyFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('No se pudo leer el historial.'),
                  );
                }
                final history = snapshot.data;
                if (history == null) {
                  return const Center(child: CircularProgressIndicator());
                }

                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SectionTitle(
                      icon: Icons.history,
                      title: 'Historial de entrenamientos',
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.fitness_center),
                      label: const Text('Historial por ejercicio'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ExerciseHistoryScreen(history: history),
                        ),
                      ),
                    ),
                    if (history.isEmpty)
                      Card(
                        color: const Color(0xFF121821),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            'Aún no hay entrenamientos guardados. Completa uno para verlo aquí.',
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.4,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ),
                      )
                    else
                      ...history.map(
                        (item) => _WorkoutHistoryCard(
                          summary: item,
                          history: history,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkoutHistoryCard extends StatelessWidget {
  const _WorkoutHistoryCard({required this.summary, required this.history});

  final SavedWorkoutSummary summary;
  final List<SavedWorkoutSummary> history;

  @override
  Widget build(BuildContext context) {
    final chips = [
      if (summary.workoutType != 'importado') ...[
        _HistoryChip(label: 'Sensación: ${summary.feeling}'),
        _HistoryChip(label: 'Dificultad ${summary.difficulty}/10'),
        _HistoryChip(
          label: summary.cardioCompleted ? 'Cardio sí' : 'Cardio no',
        ),
        _HistoryChip(label: summary.hasPain ? 'Con molestia' : 'Sin molestia'),
      ],
      if (summary.isFreeWorkout || summary.performanceLogs.isNotEmpty) ...[
        _HistoryChip(label: 'Ejercicios: ${summary.registeredExerciseCount}'),
        _HistoryChip(label: 'Series: ${summary.registeredSetCount}'),
      ],
      if (!summary.isFreeWorkout)
        _HistoryChip(label: 'Cambios: ${summary.replacedExercisesCount}'),
      _HistoryChip(label: 'Rendimiento: ${summary.registeredPerformanceCount}'),
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: const Color(0xFF121821),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: ExpansionTile(
        title: Text(
          summary.workoutName,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        subtitle: Text(summary.savedAtText),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: chips),
          if (summary.painNote.isNotEmpty)
            Text('Molestia: ${summary.painNote}'),
          if (summary.notes.isNotEmpty) Text('Notas: ${summary.notes}'),
          if (summary.performanceLogs.isEmpty)
            const Text(
              'Este entrenamiento no tiene detalle de series guardado.',
            ),
          for (final exercise in summary.performanceLogs)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${exercise.order}. ${exercise.exerciseName}'),
              subtitle: Text(
                [
                  if (exercise.originalExerciseName case final original?)
                    'Sustituye a $original',
                  for (final set in exercise.sets)
                    workoutSetText(set, showStatus: true),
                  if (exercise.sets.isEmpty) 'Sin series registradas',
                ].join('\n'),
              ),
              trailing: const Icon(Icons.history),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ExerciseHistoryScreen(
                    history: history,
                    initialExercise: exercise,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryChip extends StatelessWidget {
  const _HistoryChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      backgroundColor: const Color(0xFF00E0A4).withValues(alpha: 0.10),
      side: BorderSide(color: const Color(0xFF00E0A4).withValues(alpha: 0.16)),
    );
  }
}
