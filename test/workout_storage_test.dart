import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto_fisico_definitivo/models/exercise_performance_log.dart';
import 'package:proyecto_fisico_definitivo/models/exercise_set_log.dart';
import 'package:proyecto_fisico_definitivo/models/imported_workout_draft.dart';
import 'package:proyecto_fisico_definitivo/models/imported_workout_routine.dart';
import 'package:proyecto_fisico_definitivo/models/saved_workout_summary.dart';
import 'package:proyecto_fisico_definitivo/services/exercise_progress.dart';
import 'package:proyecto_fisico_definitivo/services/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const legacy = {
  'workoutName': 'Resumen antiguo',
  'feeling': 'Bien',
  'difficulty': 6,
  'savedAtText': '2026-11-25 17:00:00',
  'hasPain': false,
};

const logs = [
  ExercisePerformanceLog(
    exerciseId: 'press',
    exerciseName: 'Press en máquina',
    originalExerciseName: 'Press de banca',
    order: 2,
    sets: [
      ExerciseSetLog(
        number: 1,
        kg: '22,5',
        reps: '10',
        rir: 2,
        notes: 'Con pausa',
        explicitStatus: ExerciseSetStatus.completed,
      ),
      ExerciseSetLog(number: 2, kg: '', reps: ''),
    ],
  ),
];

SavedWorkoutSummary session(String id) => SavedWorkoutSummary(
  sessionId: id,
  routineId: 'rutina',
  dayId: 'day-1',
  workoutName: 'Empuje',
  feeling: 'Normal',
  difficulty: 4,
  cardioCompleted: true,
  replacedExercisesCount: 1,
  registeredPerformanceCount: 1,
  hasPain: true,
  notes: 'Nota de sesión',
  painNote: 'Molestia leve',
  savedAtText: '2026-11-26 17:00:00',
  savedAtIso: '2026-11-26T17:00:00Z',
  performanceLogs: logs,
);

const day = PlannedWorkoutDay(
  ordinal: 1,
  name: 'Empuje',
  weekday: 'lunes',
  exercises: [
    PlannedWorkoutExercise(
      name: 'Press de banca',
      order: 1,
      setsText: '2',
      repsText: '6–10',
      rirText: '1*',
      restText: '90–120 s',
    ),
  ],
);

ImportedWorkoutRoutine routine(String id, String hash, String name) =>
    ImportedWorkoutRoutine(
      id: id,
      name: name,
      documentName: '$name.pdf',
      documentHash: hash,
      days: const [day],
      templateVersion: 1,
      status: RoutineImportStatus.confirmed,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('El resumen histórico sin detalle sigue siendo legible', () async {
    SharedPreferences.setMockInitialValues({
      'workout_history': jsonEncode([legacy]),
      'last_workout_summary': jsonEncode(legacy),
    });
    final old = (await LocalStorageService.getWorkoutHistory()).single;
    expect(old.workoutName, 'Resumen antiguo');
    expect(old.performanceLogs, isEmpty);
    expect(old.sessionId, isNull);
    expect((await LocalStorageService.getLastWorkout())?.difficulty, 6);
  });

  test('Detalle y objetivos sobreviven la serialización JSON', () {
    final original = session('s-1');
    final decoded = SavedWorkoutSummary.fromJson(
      jsonDecode(jsonEncode(original.toJson())),
    );
    expect(decoded.toJson(), original.toJson());
    expect(decoded.performanceLogs.single.sets.first.weightKg, 22.5);
    expect(decoded.performanceLogs.single.sets.first.repetitions, 10);
    final plan = routine('rutina', 'sha', 'Empuje');
    final parsed = ImportedWorkoutRoutine.fromJson(
      jsonDecode(jsonEncode(plan.toJson())),
    );
    expect(parsed.toJson(), plan.toJson());
    expect(parsed.days.single.exercises.single.restSeconds?.max, 120);
    expect(
      () => ImportedWorkoutRoutine.fromJson({
        ...plan.toJson(),
        'schemaVersion': 999,
      }),
      throwsFormatException,
    );
  });

  test(
    'Escrituras concurrentes, reintento y más de 20 sesiones conservan todos los registros',
    () async {
      SharedPreferences.setMockInitialValues({
        'workout_history': jsonEncode([legacy]),
      });
      await Future.wait([
        for (var index = 0; index < 24; index++)
          LocalStorageService.saveWorkoutToHistory(
            session('sesión-${index.toString().padLeft(2, '0')}'),
          ),
      ]);
      await LocalStorageService.saveWorkoutToHistory(session('sesión-23'));
      final history = await LocalStorageService.getWorkoutHistory();
      expect(history, hasLength(25));
      expect(history.last.workoutName, 'Resumen antiguo');
      expect(
        history.first.performanceLogs.single.toJson(),
        logs.single.toJson(),
      );
      expect(
        (await LocalStorageService.getLastWorkout())?.sessionId,
        'sesión-23',
      );
    },
  );

  test(
    'Duplicado por contenido o nombre requiere confirmación explícita',
    () async {
      expect(
        await LocalStorageService.saveImportedRoutine(
          routine('a', 'sha-a', 'Empuje'),
        ),
        isNull,
      );
      expect(
        (await LocalStorageService.saveImportedRoutine(
          routine('b', 'sha-a', 'Copia'),
        ))?.id,
        'a',
      );
      expect(
        (await LocalStorageService.saveImportedRoutine(
          routine('c', 'sha-b', 'empuje'),
        ))?.id,
        'a',
      );
      expect(
        await LocalStorageService.saveImportedRoutine(
          routine('d', 'sha-d', 'Tirón'),
        ),
        isNull,
      );
      expect((await LocalStorageService.getImportedRoutines()).activeId, 'd');
      await LocalStorageService.setActiveRoutine('a');
      expect((await LocalStorageService.getImportedRoutines()).activeId, 'a');
      expect(
        await LocalStorageService.saveImportedRoutine(
          routine('b', 'sha-a', 'Copia'),
          replaceId: 'a',
        ),
        isNull,
      );
      final library = await LocalStorageService.getImportedRoutines();
      expect(library.routines.map((item) => item.name), ['Tirón', 'Copia']);
      expect(library.activeId, 'a');
    },
  );

  test(
    'Borrador se recupera con objetivos y el cierre es idempotente',
    () async {
      const draft = ImportedWorkoutDraft(
        sessionId: 's-1',
        day: day,
        exercises: logs,
        notes: 'Retomar mañana',
      );
      await LocalStorageService.saveImportedDraft('rutina', draft);
      final loaded = await LocalStorageService.getImportedDraft(
        'rutina',
        day.id,
      );
      expect(loaded?.toJson(), draft.toJson());
      await LocalStorageService.finishImportedWorkout(session('s-1'));
      await LocalStorageService.finishImportedWorkout(session('s-1'));
      expect(
        await LocalStorageService.getImportedDraft('rutina', day.id),
        isNull,
      );
      expect(
        (await LocalStorageService.getWorkoutHistory())
            .single
            .performanceLogs
            .single
            .toJson(),
        logs.single.toJson(),
      );
    },
  );

  test(
    'Comparación señala mejora, mantenimiento, descenso y cambios mixtos',
    () {
      const previous = [ExerciseSetLog(kg: '20', reps: '10')];
      expect(
        ExerciseProgress.compare([
          const ExerciseSetLog(kg: '22,5', reps: '10'),
        ], previous),
        ExerciseChange.improved,
      );
      expect(
        ExerciseProgress.compare(previous, previous),
        ExerciseChange.maintained,
      );
      expect(
        ExerciseProgress.compare([
          const ExerciseSetLog(kg: '20', reps: '9'),
        ], previous),
        ExerciseChange.declined,
      );
      expect(
        ExerciseProgress.compare([
          const ExerciseSetLog(kg: '22,5', reps: '9'),
        ], previous),
        ExerciseChange.mixed,
      );
      expect(
        ExerciseProgress.compare([
          const ExerciseSetLog(kg: '', reps: '10'),
        ], previous),
        ExerciseChange.incomparable,
      );
    },
  );
}
