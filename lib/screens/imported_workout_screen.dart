import 'package:flutter/material.dart';

import '../exercise_library/exercise_library_service.dart';
import '../models/exercise_library_item.dart';
import '../models/exercise_performance_log.dart';
import '../models/exercise_set_log.dart';
import '../models/imported_workout_draft.dart';
import '../models/imported_workout_routine.dart';
import '../models/saved_workout_summary.dart';
import '../services/exercise_progress.dart';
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
  final _scroll = ScrollController();
  late int _exerciseIndex = _firstPendingExercise();
  _EditableSet? _selectedSet;
  final _rest = RestCountdown();
  bool _dirty = false;
  bool _busy = false;

  @override
  void dispose() {
    _rest.dispose();
    _scroll.dispose();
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
    for (final (index, exercise) in _exercises.indexed) {
      for (final set in exercise.sets) {
        final problem = set.validationError(
          requireReps: finish && set.completed,
        );
        if (problem != null) {
          _focusExercise(index, set: set);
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
        final next = _exercises.indexOf(exercise) + 1;
        _exercises.insert(next, substitute);
        _exerciseIndex = next;
        _selectedSet = null;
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

  int _firstPendingExercise() {
    final index = _exercises.indexWhere(
      (exercise) =>
          exercise.sets.isEmpty || exercise.sets.any((set) => !set.completed),
    );
    if (index >= 0) return index;
    return _exercises.isEmpty ? 0 : _exercises.length - 1;
  }

  _EditableSet? _currentSet(_EditableExercise exercise) {
    final selected = _selectedSet;
    if (selected != null && exercise.sets.contains(selected)) return selected;
    return exercise.sets.where((set) => !set.completed).firstOrNull ??
        exercise.sets.lastOrNull;
  }

  void _focusExercise(int index, {_EditableSet? set}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _exerciseIndex = index;
      _selectedSet = set;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _chooseExercise() async {
    final index = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Elegir ejercicio'),
        children: [
          for (final (index, exercise) in _exercises.indexed)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, index),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(exercise.name),
                subtitle: Text(
                  '${exercise.sets.where((set) => set.completed).length}/${exercise.sets.length} series',
                ),
                trailing: index == _exerciseIndex
                    ? const Icon(Icons.check)
                    : null,
              ),
            ),
        ],
      ),
    );
    if (mounted && index != null) _focusExercise(index);
  }

  Future<void> _chooseSet(
    _EditableExercise exercise,
    _EditableSet current,
  ) async {
    final selected = await showDialog<_EditableSet>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Elegir serie'),
        children: [
          for (final set in exercise.sets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, set),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Serie ${set.number}'),
                subtitle: Text(set.completed ? 'Completada' : 'Pendiente'),
                trailing: identical(set, current)
                    ? const Icon(Icons.check)
                    : null,
              ),
            ),
        ],
      ),
    );
    if (mounted && selected != null) setState(() => _selectedSet = selected);
  }

  void _completeSet(_EditableExercise exercise, _EditableSet set) {
    final problem = set.validationError(requireReps: true);
    if (problem != null) {
      _message(problem);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _recordRest(exercise, set);
    setState(() {
      set.completed = true;
      _dirty = true;
      _selectedSet =
          exercise.sets.where((item) => !item.completed).firstOrNull ?? set;
    });
  }

  void _addSet(_EditableExercise exercise) {
    final set = _EditableSet((exercise.sets.lastOrNull?.number ?? 0) + 1);
    setState(() {
      exercise.sets.add(set);
      _selectedSet = set;
      _dirty = true;
    });
  }

  Future<void> _editNote(String title, TextEditingController notes) async {
    var value = notes.text;
    final edited = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: value,
          maxLines: 4,
          onChanged: (text) => value = text,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, value),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (!mounted || edited == null || edited == notes.text) return;
    setState(() {
      notes.text = edited;
      _dirty = true;
    });
  }

  Future<void> _takeAction(
    _WorkoutAction action,
    _EditableExercise? exercise,
    _EditableSet? set,
  ) async {
    switch (action) {
      case _WorkoutAction.addSet:
        _addSet(exercise!);
      case _WorkoutAction.replace:
        await _replace(exercise!);
      case _WorkoutAction.setNote:
        await _editNote('Nota de la serie', set!.notes);
      case _WorkoutAction.undoSet:
        setState(() {
          set!.completed = false;
          _dirty = true;
        });
      case _WorkoutAction.sessionNote:
        await _editNote('Notas de la sesión', _notes);
      case _WorkoutAction.save:
        await _save(finish: false);
      case _WorkoutAction.finish:
        await _save(finish: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exercise = _exercises.elementAtOrNull(_exerciseIndex);
    final set = exercise == null ? null : _currentSet(exercise);

    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Inter'),
      ),
      child: PopScope(
        canPop: !_dirty && !_busy,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_busy) _leave();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text('Día ${_day.ordinal} · ${_day.name}'),
            actions: [
              IconButton(
                tooltip: 'Elegir ejercicio',
                onPressed: _busy || exercise == null ? null : _chooseExercise,
                icon: const Icon(Icons.view_list_outlined),
              ),
              PopupMenuButton<_WorkoutAction>(
                enabled: !_busy,
                tooltip: 'Opciones de la sesión',
                onSelected: (action) => _takeAction(action, exercise, set),
                itemBuilder: (context) => [
                  if (exercise != null) ...[
                    const PopupMenuItem(
                      value: _WorkoutAction.addSet,
                      child: Text('Añadir serie'),
                    ),
                    const PopupMenuItem(
                      value: _WorkoutAction.replace,
                      child: Text('Sustituir ejercicio'),
                    ),
                  ],
                  if (set != null)
                    const PopupMenuItem(
                      value: _WorkoutAction.setNote,
                      child: Text('Nota de la serie'),
                    ),
                  if (set?.completed == true)
                    const PopupMenuItem(
                      value: _WorkoutAction.undoSet,
                      child: Text('Desmarcar serie'),
                    ),
                  const PopupMenuItem(
                    value: _WorkoutAction.sessionNote,
                    child: Text('Notas de la sesión'),
                  ),
                  const PopupMenuItem(
                    value: _WorkoutAction.save,
                    child: Text('Guardar progreso'),
                  ),
                  const PopupMenuItem(
                    value: _WorkoutAction.finish,
                    child: Text('Finalizar sesión'),
                  ),
                ],
              ),
            ],
          ),
          body: WorkoutRestLayout(
            countdown: _rest,
            focused: true,
            child: SafeArea(
              top: false,
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Builder(
                    builder: (context) => ListView(
                      controller: _scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(17, 8, 17, 18),
                      children: [
                        if (_busy) const LinearProgressIndicator(),
                        if (exercise == null)
                          const Text('Este día no tiene ejercicios.')
                        else
                          ..._exerciseContent(context, exercise, set),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _exerciseContent(
    BuildContext context,
    _EditableExercise exercise,
    _EditableSet? set,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final completed = exercise.sets.where((item) => item.completed).length;
    final total = exercise.sets.length;
    final nextExercise = _exerciseIndex + 1 < _exercises.length;
    final allDone = total > 0 && completed == total;
    final recent = ExerciseProgress.historyFor(
      widget.history,
      exercise.toLog(order: 1),
    ).firstOrNull;
    final recentSet =
        recent?.sets.where((item) => item.number == set?.number).firstOrNull ??
        recent?.sets.firstOrNull;
    final recentValues = [
      if (recentSet?.weightKg != null) '${recentSet!.kg} kg',
      if (recentSet?.repetitions != null) '${recentSet!.reps} reps',
    ];

    return [
      Row(
        children: [
          Expanded(
            child: Text(
              widget.routine.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Ejercicio ${_exerciseIndex + 1} de ${_exercises.length}',
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: (_exerciseIndex + 1) / _exercises.length,
        minHeight: 4,
        borderRadius: BorderRadius.circular(4),
        semanticsLabel: 'Posición en la sesión',
      ),
      const SizedBox(height: 16),
      Text(
        exercise.name,
        style: TextStyle(
          fontFamily: 'Barlow Condensed',
          fontSize: 43,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
          height: .98,
        ),
      ),
      if (exercise.name != exercise.plan.name)
        Text('Sustituye a ${exercise.plan.name}'),
      const SizedBox(height: 11),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            _WorkoutTarget(label: 'Series', value: exercise.plan.setsText),
            _WorkoutTarget(
              label: 'Reps',
              value: exercise.plan.repsText,
              separated: true,
            ),
            _WorkoutTarget(
              label: 'RIR',
              value: exercise.plan.rirText,
              separated: true,
            ),
          ],
        ),
      ),
      const Divider(height: 1),
      if (exercise.plan.restText.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Descanso objetivo · ${exercise.plan.restText}',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      if (exercise.plan.notes.isNotEmpty || exercise.plan.unresolved.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Indicaciones del ejercicio'),
          children: [
            if (exercise.plan.notes.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(exercise.plan.notes),
              ),
            if (exercise.plan.unresolved.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Objetivos por revisar: ${exercise.plan.unresolved.join(', ')}',
                ),
              ),
          ],
        ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        minVerticalPadding: 8,
        leading: Icon(Icons.history, color: colors.primary),
        title: Row(
          children: [
            const Expanded(child: Text('Última sesión')),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                recentValues.isEmpty
                    ? 'Sin registro'
                    : recentValues.join(' × '),
                textAlign: TextAlign.end,
                style: theme.textTheme.labelLarge,
              ),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right, size: 18),
        onTap: _busy ? null : () => _history(exercise),
      ),
      if (set != null) ...[
        Row(
          children: [
            Expanded(
              child: Text(
                set.number <= total
                    ? 'Serie ${set.number} de $total'
                    : 'Serie ${set.number}',
                style: theme.textTheme.titleMedium,
              ),
            ),
            Tooltip(
              message: 'Elegir serie',
              child: TextButton.icon(
                onPressed: _busy ? null : () => _chooseSet(exercise, set),
                icon: const Icon(Icons.unfold_more, size: 16),
                label: Text('$completed/$total hechas'),
              ),
            ),
          ],
        ),
        KeyedSubtree(
          key: ObjectKey(set),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: _numberField(
                  'Peso · kg',
                  set.kg,
                  decimal: true,
                  onChanged: () => _recordRest(exercise, set),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: _numberField(
                  'Reps',
                  set.reps,
                  onChanged: () => _recordRest(exercise, set),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: _numberField('RIR', set.rir)),
            ],
          ),
        ),
        if (set.notes.text.trim().isNotEmpty)
          TextButton(
            onPressed: _busy
                ? null
                : () => _editNote('Nota de la serie', set.notes),
            child: Text(
              set.notes.text.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          )
        else
          const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy ? null : () => _completeSet(exercise, set),
          icon: const Icon(Icons.check),
          label: Text(set.completed ? 'Actualizar serie' : 'Completar serie'),
        ),
        if (allDone)
          FilledButton.tonalIcon(
            onPressed: _busy
                ? null
                : nextExercise
                ? () => _focusExercise(_exerciseIndex + 1)
                : () => _save(finish: true),
            icon: Icon(
              nextExercise ? Icons.arrow_forward : Icons.flag_outlined,
            ),
            label: Text(
              nextExercise ? 'Siguiente ejercicio' : 'Finalizar sesión',
            ),
          ),
      ] else
        FilledButton.icon(
          onPressed: _busy ? null : () => _addSet(exercise),
          icon: const Icon(Icons.add),
          label: const Text('Añadir serie'),
        ),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (_exerciseIndex > 0)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _focusExercise(_exerciseIndex - 1),
              child: const Text('Anterior'),
            ),
          const Spacer(),
          if (nextExercise && !allDone)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _focusExercise(_exerciseIndex + 1),
              child: const Text('Siguiente ejercicio'),
            ),
        ],
      ),
    ];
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

  Widget _numberField(
    String label,
    TextEditingController controller, {
    bool decimal = false,
    VoidCallback? onChanged,
  }) => TextField(
    enabled: !_busy,
    controller: controller,
    decoration: InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
    ),
    style: const TextStyle(
      fontFamily: 'Barlow Condensed',
      fontSize: 30,
      fontWeight: FontWeight.w600,
      fontFeatures: [FontFeature.tabularFigures()],
    ),
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    onChanged: (_) {
      _changed();
      onChanged?.call();
    },
  );
}

enum _WorkoutAction {
  addSet,
  replace,
  setNote,
  undoSet,
  sessionNote,
  save,
  finish,
}

class _WorkoutTarget extends StatelessWidget {
  const _WorkoutTarget({
    required this.label,
    required this.value,
    this.separated = false,
  });

  final String label;
  final String value;
  final bool separated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: EdgeInsets.only(left: separated ? 12 : 0, right: 6),
        decoration: separated
            ? BoxDecoration(
                border: Border(
                  left: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(
                fontFamily: 'Barlow Condensed',
                fontSize: 25,
                fontWeight: FontWeight.w600,
                height: 1.05,
              ),
            ),
          ],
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
    if (requireReps && (values.repetitions ?? 0) <= 0) {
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
