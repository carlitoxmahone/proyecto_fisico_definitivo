import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../models/imported_workout_routine.dart';
import '../services/local_storage_service.dart';
import '../services/workout_pdf_import_service.dart';

class ImportWorkoutPdfScreen extends StatefulWidget {
  const ImportWorkoutPdfScreen({super.key});

  @override
  State<ImportWorkoutPdfScreen> createState() => _ImportWorkoutPdfScreenState();
}

class _ImportWorkoutPdfScreenState extends State<ImportWorkoutPdfScreen> {
  final _name = TextEditingController();
  ImportedWorkoutRoutine? _source;
  List<PlannedWorkoutDay> _days = [];
  List<String> _warnings = [];
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _select() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'PDF',
            extensions: ['pdf'],
            mimeTypes: ['application/pdf'],
            uniformTypeIdentifiers: ['com.adobe.pdf'],
          ),
        ],
      );
      if (file == null || !mounted) return;
      setState(() {
        _source = null;
        _days = [];
        _warnings = [];
      });
      final (routine, warnings) = await WorkoutPdfImportService().read(
        file.name,
        await file.readAsBytes(),
      );
      if (!mounted) return;
      _name.text = routine.name;
      setState(() {
        _source = routine;
        _days = routine.days;
        _warnings = warnings;
      });
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'No se pudo leer el PDF en este dispositivo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty ||
        _days.isEmpty ||
        _days.any(
          (day) =>
              day.name.isEmpty ||
              day.exercises.isEmpty ||
              day.exercises.any((exercise) => exercise.name.isEmpty),
        )) {
      setState(
        () => _error = 'Indica un nombre y añade ejercicios a todos los días.',
      );
      return;
    }
    final confirmed = await _confirm(
      'Guardar y activar rutina',
      'Comprueba que los días, ejercicios y objetivos coinciden con el PDF. '
          'Los objetivos sin interpretar se conservarán tal como aparecen en la vista previa.',
    );
    if (!confirmed || !mounted) return;
    final source = _source!;
    final routine = ImportedWorkoutRoutine(
      id: source.id,
      name: name,
      documentName: source.documentName,
      documentHash: source.documentHash,
      templateVersion: source.templateVersion,
      status: RoutineImportStatus.confirmed,
      days: List.of(_days)..sort((a, b) => a.ordinal.compareTo(b.ordinal)),
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final duplicate = await LocalStorageService.saveImportedRoutine(routine);
      if (!mounted) return;
      if (duplicate != null) {
        final replace = await _confirm(
          'Rutina duplicada',
          'Ya existe «${duplicate.name}» (${duplicate.documentName}). '
              'Confirma si deseas reemplazar su planificación.',
        );
        if (!replace || !mounted) return;
        final other = await LocalStorageService.saveImportedRoutine(
          routine,
          replaceId: duplicate.id,
        );
        if (other != null) {
          setState(
            () => _error =
                'También coincide con «${other.name}». Cambia el nombre y vuelve a intentar.',
          );
          return;
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = 'No se pudo guardar la rutina.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _editDay({int? index}) async {
    final day = index == null ? null : _days[index];
    final fields = await _edit('Día de entrenamiento', {
      'Número de sesión': day?.ordinal.toString() ?? '',
      'Nombre': day?.name ?? '',
      'Día de la semana (opcional)': day?.weekday ?? '',
    });
    if (fields == null || !mounted) return;
    final ordinal = int.tryParse(fields[0]);
    if (ordinal == null ||
        ordinal < 1 ||
        fields[1].isEmpty ||
        _days.any((item) => item.ordinal == ordinal && item != day)) {
      setState(
        () => _error =
            'Cada día debe tener un nombre y un número de sesión único.',
      );
      return;
    }
    final edited = PlannedWorkoutDay(
      ordinal: ordinal,
      name: fields[1],
      weekday: fields[2].isEmpty ? null : fields[2],
      exercises: day?.exercises ?? [],
    );
    setState(() {
      _error = null;
      if (index == null) {
        _days.add(edited);
      } else {
        _days[index] = edited;
      }
    });
  }

  Future<void> _editExercise(int dayIndex, {int? index}) async {
    final exercises = _days[dayIndex].exercises;
    final exercise = index == null ? null : exercises[index];
    final fields = await _edit('Ejercicio planificado', {
      'Ejercicio': exercise?.name ?? '',
      'Series efectivas': exercise?.setsText ?? '',
      'Repeticiones': exercise?.repsText ?? '',
      'RIR': exercise?.rirText ?? '',
      'Descanso (s o min)': exercise?.restText ?? '',
      'Notas': exercise?.notes ?? '',
    });
    if (fields == null || !mounted) return;
    final updated = List.of(exercises);
    final edited = PlannedWorkoutExercise(
      name: fields[0],
      order: index == null ? updated.length + 1 : index + 1,
      setsText: fields[1],
      repsText: fields[2],
      rirText: fields[3],
      restText: fields[4],
      notes: fields[5],
    );
    if (index == null) {
      updated.add(edited);
    } else {
      updated[index] = edited;
    }
    _updateExercises(dayIndex, updated);
  }

  void _updateExercises(int dayIndex, List<PlannedWorkoutExercise> exercises) {
    final day = _days[dayIndex];
    setState(() {
      _error = null;
      _days[dayIndex] = PlannedWorkoutDay(
        ordinal: day.ordinal,
        name: day.name,
        weekday: day.weekday,
        exercises: [
          for (final (index, item) in exercises.indexed)
            PlannedWorkoutExercise(
              name: item.name,
              order: index + 1,
              setsText: item.setsText,
              repsText: item.repsText,
              rirText: item.rirText,
              restText: item.restText,
              notes: item.notes,
            ),
        ],
      );
    });
  }

  Future<List<String>?> _edit(String title, Map<String, String> fields) async {
    final values = fields.values.toList();
    return showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, label) in fields.keys.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextFormField(
                  initialValue: values[index],
                  decoration: InputDecoration(labelText: label),
                  onChanged: (value) => values[index] = value,
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              values.map((value) => value.trim()).toList(),
            ),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Importar rutina PDF')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : _select,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Seleccionar PDF'),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error case final error?)
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_source case final source?) ...[
              const SizedBox(height: 16),
              Text(source.documentName),
              TextFormField(
                controller: _name,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la rutina',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${_days.fold<int>(0, (total, day) => total + day.effectiveSets)} series efectivas reconocidas',
              ),
              if (_warnings.isNotEmpty)
                ExpansionTile(
                  title: Text('${_warnings.length} avisos de lectura'),
                  children: [
                    for (final warning in _warnings)
                      ListTile(title: Text(warning)),
                  ],
                ),
              for (final (dayIndex, day) in _days.indexed)
                Card(
                  child: ExpansionTile(
                    key: ObjectKey(day),
                    initiallyExpanded: true,
                    title: Text('Día ${day.ordinal} · ${day.name}'),
                    subtitle: Text(
                      [
                        ?day.weekday,
                        '${day.effectiveSets} series reconocidas',
                      ].join(' · '),
                    ),
                    children: [
                      for (final (index, exercise) in day.exercises.indexed)
                        ListTile(
                          title: Text(exercise.name),
                          subtitle: Text(
                            [
                              '${exercise.setsText} series · ${exercise.repsText} reps · RIR ${exercise.rirText} · ${exercise.restText}',
                              if (exercise.notes.isNotEmpty) exercise.notes,
                              if (exercise.unresolved.isNotEmpty)
                                'Revisar ${exercise.unresolved.join(', ')}',
                            ].join('\n'),
                          ),
                          onTap: _busy
                              ? null
                              : () => _editExercise(dayIndex, index: index),
                          trailing: IconButton(
                            tooltip: 'Quitar ejercicio de la vista previa',
                            onPressed: _busy
                                ? null
                                : () => _updateExercises(
                                    dayIndex,
                                    List.of(day.exercises)..removeAt(index),
                                  ),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                        ),
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _editDay(index: dayIndex),
                            child: const Text('Editar día'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _editExercise(dayIndex),
                            child: const Text('Añadir ejercicio'),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () =>
                                      setState(() => _days.removeAt(dayIndex)),
                            child: const Text('Quitar día'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              OutlinedButton(
                onPressed: _busy ? null : () => _editDay(),
                child: const Text('Añadir día'),
              ),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Revisar y guardar'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
