import 'package:flutter/material.dart';

import '../exercise_library/exercise_library_service.dart';
import '../models/exercise_library_item.dart';
import '../models/exercise_performance_log.dart';
import '../models/exercise_set_log.dart';
import '../models/imported_workout_draft.dart';
import '../models/imported_workout_routine.dart';
import '../models/saved_workout_summary.dart';
import '../services/local_storage_service.dart';
import '../services/rest_countdown.dart';
import '../widgets/workout_rest_layout.dart';
import 'exercise_history_screen.dart';

class ImportedWorkoutScreen extends StatefulWidget {
  const ImportedWorkoutScreen({
    super.key,
    required this.routine,
    required this.day,
    required this.history,
    this.draft,
  });

  final ImportedWorkoutRoutine routine;
  final PlannedWorkoutDay day;
  final ImportedWorkoutDraft? draft;
  final List<SavedWorkoutSummary> history;

  @override
  State<ImportedWorkoutScreen> createState() => _ImportedWorkoutScreenState();
}

class _ImportedWorkoutScreenState extends State<ImportedWorkoutScreen> {
  late final _day = widget.draft?.day ?? widget.day;
  late final _id =
      widget.draft?.sessionId ?? SavedWorkoutSummary.newSessionId();
  late final _notes = TextEditingController(text: widget.draft?.notes);
  late final _exercises = [
    for (final (index, exercise) in _day.exercises.indexed)
      _EditableExercise(
        exercise,
        widget.draft?.exercises.elementAtOrNull(index),
      ),
  ];
  final _form = GlobalKey<FormState>();
  final _rest = RestCountdown();
  bool _dirty = false;
  bool _busy = false;

  @override
  void dispose() {
    _rest.dispose();
    _notes.dispose();
    for (final exercise in _exercises) {
      exercise.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _leave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambios sin guardar'),
        content: const Text(
          'Los cambios posteriores al último guardado se perderán al salir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Seguir entrenando'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (mounted && leave == true) Navigator.of(context).pop();
  }

  Future<void> _save({required bool finish}) async {
    if (_busy) return;
    if (!_validate(finish: finish)) return;
    final exercises = [
      for (final (index, item) in _exercises.indexed)
        item.toLog(order: index + 1),
    ];
    final completed = exercises.fold<int>(
      0,
      (total, exercise) =>
          total +
          exercise.sets
              .where((set) => set.status == ExerciseSetStatus.completed)
              .length,
    );
    if (finish && completed == 0) {
      _message('Marca al menos una serie como completada.');
      return;
    }

    setState(() => _busy = true);
    try {
      if (finish) {
        final savedAt = DateTime.now();
        final exerciseCount = exercises
            .where(
              (exercise) => exercise.sets.any(
                (set) => set.status == ExerciseSetStatus.completed,
              ),
            )
            .length;
        await LocalStorageService.finishImportedWorkout(
          SavedWorkoutSummary(
            sessionId: _id,
            routineId: widget.routine.id,
            dayId: _day.id,
            workoutName:
                '${widget.routine.name} · Día ${_day.ordinal} ${_day.name}',
            workoutType: 'importado',
            feeling: '',
            difficulty: 0,
            cardioCompleted: false,
            replacedExercisesCount: exercises
                .where((exercise) => exercise.originalExerciseName != null)
                .length,
            registeredPerformanceCount: exerciseCount,
            registeredExerciseCount: exerciseCount,
            registeredSetCount: completed,
            hasPain: false,
            savedAtText: savedAt.toString(),
            savedAtIso: savedAt.toUtc().toIso8601String(),
            notes: _notes.text.trim(),
            performanceLogs: exercises,
          ),
        );
      } else {
        await LocalStorageService.saveImportedDraft(
          widget.routine.id,
          ImportedWorkoutDraft(
            sessionId: _id,
            day: PlannedWorkoutDay(
              ordinal: _day.ordinal,
              name: _day.name,
              weekday: _day.weekday,
              exercises: [for (final item in _exercises) item.plan],
            ),
            exercises: exercises,
            notes: _notes.text.trim(),
          ),
        );
      }
      if (!mounted) return;
      setState(() => _dirty = false);
      if (finish) {
        Navigator.of(context).pop(true);
      } else {
        _message(
          'Progreso guardado. Puedes retomar este día desde Mis rutinas.',
        );
      }
    } catch (error) {
      if (mounted) _message('No se pudo guardar la sesión.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _validate({required bool finish}) {
    for (final exercise in _exercises) {
      for (final set in exercise.sets) {
        final problem = set.validationError(requireReps: finish);
        if (problem != null) {
          if (finish) _form.currentState!.validate();
          _message('${exercise.name}, serie ${set.number}: $problem');
          return false;
        }
      }
    }
    return true;
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _replace(_EditableExercise exercise) async {
    final selected = await showDialog<ExerciseLibraryItem>(
      context: context,
      builder: (_) => const _SubstitutionDialog(),
    );
    if (!mounted || selected == null || selected.name == exercise.name) return;
    final retained = exercise.sets.where((set) => set.hasInput).toList();
    setState(() {
      if (retained.isEmpty) {
        exercise.name = selected.name;
        exercise.id = selected.id;
      } else {
        final remaining = exercise.sets.length - retained.length;
        final discarded = exercise.sets.where((set) => !set.hasInput).toList();
        exercise.sets.removeWhere((set) => !set.hasInput);
        final substitute = _EditableExercise(
          exercise.plan,
          ExercisePerformanceLog(
            exerciseName: selected.name,
            exerciseId: selected.id,
            sets: List.generate(
              remaining,
              (index) => ExerciseSetLog(number: index + 1, kg: '', reps: ''),
            ),
          ),
        );
        _exercises.insert(_exercises.indexOf(exercise) + 1, substitute);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          for (final set in discarded) {
            set.dispose();
          }
        });
      }
      _dirty = true;
    });
    if (retained.isNotEmpty) {
      _message('Se conservaron las series anotadas de ${exercise.name}.');
    }
  }

  void _history(_EditableExercise exercise) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExerciseHistoryScreen(
          history: widget.history,
          initialExercise: exercise.toLog(order: 1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty && !_busy,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_busy) _leave();
    },
    child: Scaffold(
      appBar: AppBar(title: Text('Día ${_day.ordinal} · ${_day.name}')),
      body: WorkoutRestLayout(
        countdown: _rest,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildDayProgress(context),
                  if (_busy) const LinearProgressIndicator(),
                  for (final (index, exercise) in _exercises.indexed)
                    Card(
                      key: ObjectKey(exercise),
                      margin: const EdgeInsets.only(top: 14),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHigh,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.primary,
                                  child: Text('${index + 1}'),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    exercise.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                ),
                              ],
                            ),
                            if (exercise.name != exercise.plan.name)
                              Text('Sustituye a ${exercise.plan.name}'),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                if (exercise.plan.setsText.isNotEmpty)
                                  _TargetPill(
                                    '${exercise.plan.setsText} series',
                                  ),
                                if (exercise.plan.repsText.isNotEmpty)
                                  _TargetPill('${exercise.plan.repsText} reps'),
                                if (exercise.plan.rirText.isNotEmpty)
                                  _TargetPill('RIR ${exercise.plan.rirText}'),
                                if (exercise.plan.restText.isNotEmpty)
                                  _TargetPill(
                                    'Descanso ${exercise.plan.restText}',
                                  ),
                              ],
                            ),
                            if (exercise.plan.notes.isNotEmpty)
                              Text(exercise.plan.notes),
                            if (exercise.plan.unresolved.isNotEmpty)
                              Text(
                                'Objetivos por revisar: ${exercise.plan.unresolved.join(', ')}',
                              ),
                            Wrap(
                              children: [
                                TextButton.icon(
                                  onPressed: _busy
                                      ? null
                                      : () => _history(exercise),
                                  icon: const Icon(Icons.history, size: 17),
                                  label: const Text('Cargas anteriores'),
                                ),
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _replace(exercise),
                                  child: const Text('Sustituir'),
                                ),
                              ],
                            ),
                            for (final set in exercise.sets)
                              _seriesRow(exercise, set),
                            TextButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => setState(() {
                                      exercise.sets.add(
                                        _EditableSet(
                                          (exercise.sets.lastOrNull?.number ??
                                                  0) +
                                              1,
                                        ),
                                      );
                                      _dirty = true;
                                    }),
                              icon: const Icon(Icons.add),
                              label: const Text('Añadir serie'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    enabled: !_busy,
                    controller: _notes,
                    decoration: const InputDecoration(
                      labelText: 'Notas de la sesión',
                    ),
                    onChanged: (_) => _changed(),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _save(finish: false),
                    child: const Text('Guardar progreso'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _busy ? null : () => _save(finish: true),
                    child: const Text('Finalizar sesión'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildDayProgress(BuildContext context) {
    final theme = Theme.of(context);
    final sets = _exercises.expand((exercise) => exercise.sets);
    final total = sets.length;
    final completed = sets.where((set) => set.completed).length;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.routine.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: 5),
            Text(
              total == 0
                  ? 'Sin series registradas'
                  : '$completed de $total series completadas',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (total > 0) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: completed / total,
                borderRadius: BorderRadius.circular(4),
                minHeight: 5,
                semanticsLabel: 'Series completadas',
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _recordRest(_EditableExercise exercise, _EditableSet set) {
    if (set.previouslyRecorded) return;
    _rest.record(
      set,
      set.log,
      exerciseName: exercise.name,
      seconds: exercise.plan.restSeconds?.min ?? RestCountdown.defaultSeconds,
    );
  }

  Widget _seriesRow(_EditableExercise exercise, _EditableSet set) => Card(
    key: ObjectKey(set),
    margin: const EdgeInsets.only(bottom: 8),
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(13),
      side: BorderSide(
        color: set.completed
            ? Theme.of(context).colorScheme.primary.withValues(alpha: .44)
            : Theme.of(context).colorScheme.outlineVariant,
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
      child: Column(
        children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            dense: true,
            title: Text('Serie ${set.number} completada'),
            value: set.completed,
            onChanged: _busy
                ? null
                : (value) => setState(() {
                    set.completed = value!;
                    _dirty = true;
                  }),
          ),
          Row(
            children: [
              Expanded(
                child: _numberField(
                  'kg',
                  onChanged: () => _recordRest(exercise, set),
                  set.kg,
                  decimal: true,
                  validator: (_) {
                    final kg = set.kg.text.trim();
                    return kg.isEmpty || set.log.weightKg != null
                        ? null
                        : 'Peso inválido';
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _numberField(
                  'Reps',
                  onChanged: () => _recordRest(exercise, set),
                  set.reps,
                  validator: (_) {
                    final reps = set.log.repetitions;
                    if (set.completed) {
                      return reps != null && reps > 0 ? null : 'Indica reps';
                    }
                    return set.reps.text.trim().isEmpty || reps != null
                        ? null
                        : 'Reps inválidas';
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _numberField(
                  'RIR',
                  set.rir,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    final rir = int.tryParse(value.trim());
                    return rir != null && rir >= 0 ? null : 'RIR inválido';
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            enabled: !_busy,
            controller: set.notes,
            onChanged: (_) => _changed(),
            decoration: const InputDecoration(
              labelText: 'Nota de la serie (opcional)',
            ),
          ),
        ],
      ),
    ),
  );

  Widget _numberField(
    String label,
    TextEditingController controller, {
    bool decimal = false,
    VoidCallback? onChanged,
    required FormFieldValidator<String> validator,
  }) => TextFormField(
    enabled: !_busy,
    controller: controller,
    decoration: InputDecoration(
      labelText: label,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    onChanged: (_) {
      _changed();
      onChanged?.call();
    },
    validator: validator,
  );
}

class _TargetPill extends StatelessWidget {
  const _TargetPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _EditableExercise {
  _EditableExercise(this.plan, ExercisePerformanceLog? saved)
    : name = saved?.exerciseName ?? plan.name,
      id =
          saved?.exerciseId ??
          const ExerciseLibraryService()
              .findByName(saved?.exerciseName ?? plan.name)
              ?.id,
      sets =
          saved?.sets.map((set) => _EditableSet(set.number, set)).toList() ??
          List.generate(plan.sets ?? 0, (index) => _EditableSet(index + 1));

  final PlannedWorkoutExercise plan;
  String name;
  String? id;
  final List<_EditableSet> sets;

  ExercisePerformanceLog toLog({required int order}) => ExercisePerformanceLog(
    exerciseName: name,
    exerciseId: id,
    order: order,
    originalExerciseName: name == plan.name ? null : plan.name,
    sets: [for (final set in sets) set.log],
  );

  void dispose() {
    for (final set in sets) {
      set.dispose();
    }
  }
}

class _EditableSet {
  _EditableSet(this.number, [ExerciseSetLog? saved])
    : kg = TextEditingController(text: saved?.kg),
      reps = TextEditingController(text: saved?.reps),
      rir = TextEditingController(text: saved?.rir?.toString()),
      notes = TextEditingController(text: saved?.notes),
      completed = saved?.status == ExerciseSetStatus.completed,
      previouslyRecorded = saved?.hasWeightAndReps ?? false;

  final int number;
  final TextEditingController kg;
  final TextEditingController reps;
  final TextEditingController rir;
  final TextEditingController notes;
  bool completed;
  final bool previouslyRecorded;

  bool get hasInput =>
      completed ||
      [kg, reps, rir, notes].any((field) => field.text.trim().isNotEmpty);

  String? validationError({required bool requireReps}) {
    final values = log;
    if (values.kg.isNotEmpty && values.weightKg == null) {
      return 'Peso inválido.';
    }
    if (values.reps.isNotEmpty && values.repetitions == null) {
      return 'Repeticiones inválidas.';
    }
    if (requireReps && completed && (values.repetitions ?? 0) <= 0) {
      return 'Indica las repeticiones realizadas.';
    }
    if (rir.text.trim().isNotEmpty && (values.rir == null || values.rir! < 0)) {
      return 'RIR inválido.';
    }
    return null;
  }

  ExerciseSetLog get log => ExerciseSetLog(
    number: number,
    kg: kg.text.trim(),
    reps: reps.text.trim(),
    rir: int.tryParse(rir.text.trim()),
    notes: notes.text.trim(),
    explicitStatus: completed
        ? ExerciseSetStatus.completed
        : ExerciseSetStatus.pending,
  );

  void dispose() {
    for (final field in [kg, reps, rir, notes]) {
      field.dispose();
    }
  }
}

class _SubstitutionDialog extends StatefulWidget {
  const _SubstitutionDialog();

  @override
  State<_SubstitutionDialog> createState() => _SubstitutionDialogState();
}

class _SubstitutionDialogState extends State<_SubstitutionDialog> {
  final _exercises = const ExerciseLibraryService().getAllExercises();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = _exercises
        .where((item) => item.name.toLowerCase().contains(_query))
        .toList();
    return AlertDialog(
      title: const Text('Sustituir ejercicio'),
      content: SizedBox(
        width: 400,
        height: 340,
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: 'Buscar en la biblioteca',
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: matches.length,
                itemBuilder: (context, index) => ListTile(
                  title: Text(matches[index].name),
                  onTap: () => Navigator.of(context).pop(matches[index]),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
