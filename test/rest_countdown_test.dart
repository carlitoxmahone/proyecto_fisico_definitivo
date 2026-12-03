import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto_fisico_definitivo/models/exercise_performance_log.dart';
import 'package:proyecto_fisico_definitivo/models/exercise_set_log.dart';
import 'package:proyecto_fisico_definitivo/models/imported_workout_routine.dart';
import 'package:proyecto_fisico_definitivo/models/saved_workout_summary.dart';
import 'package:proyecto_fisico_definitivo/screens/imported_workout_screen.dart';
import 'package:proyecto_fisico_definitivo/services/local_storage_service.dart';
import 'package:proyecto_fisico_definitivo/services/rest_countdown.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Empieza una vez por serie y usa el tiempo transcurrido', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 12, 3);
    final timer = RestCountdown(now: () => now);
    addTearDown(timer.dispose);

    void record(int number, String kg, String reps) => timer.record(
      number,
      ExerciseSetLog(number: number, kg: kg, reps: reps),
      exerciseName: 'Press',
      seconds: 90,
    );

    record(1, '22,5', '');
    record(1, '22,5', '0');
    expect(timer.seriesLabel, isNull);
    record(1, '22,5', '10');
    expect(timer.secondsRemaining, 90);

    now = now.add(const Duration(seconds: 32));
    await tester.pump(const Duration(seconds: 1));
    expect(timer.secondsRemaining, 58);

    record(1, '23', '10');
    expect(timer.secondsRemaining, 58);
    timer.dismiss();
    record(1, '23', '11');
    expect(timer.seriesLabel, isNull);

    record(2, '0', '8');
    expect(timer.seriesLabel, 'Press · Serie 2');
    expect(timer.secondsRemaining, 90);

    now = now.add(const Duration(seconds: 91));
    await tester.pump(const Duration(seconds: 1));
    expect(timer.secondsRemaining, 0);
    expect(timer.seriesLabel, 'Press · Serie 2');
  });

  testWidgets(
    'La sesión enfocada registra, navega y conserva la serie de un borrador',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const day = PlannedWorkoutDay(
        ordinal: 1,
        name: 'Empuje',
        exercises: [
          PlannedWorkoutExercise(
            name: 'Press',
            order: 1,
            setsText: '2',
            repsText: '6–10',
            rirText: '2',
            restText: '2–3 min',
          ),
          PlannedWorkoutExercise(
            name: 'Remo',
            order: 2,
            setsText: '2',
            repsText: '8–12',
            rirText: '2',
            restText: '90 s',
          ),
        ],
      );
      const routine = ImportedWorkoutRoutine(
        id: 'testing',
        name: 'Rutina de prueba',
        documentName: 'prueba.pdf',
        documentHash: 'testing',
        days: [day],
      );
      const history = [
        SavedWorkoutSummary(
          workoutName: 'Empuje',
          feeling: 'Normal',
          difficulty: 4,
          cardioCompleted: false,
          replacedExercisesCount: 0,
          registeredPerformanceCount: 1,
          hasPain: false,
          savedAtText: '2026-11-25',
          performanceLogs: [
            ExercisePerformanceLog(
              exerciseName: 'Press',
              sets: [ExerciseSetLog(kg: '20', reps: '9')],
            ),
          ],
        ),
      ];
      await tester.pumpWidget(
        const MaterialApp(
          home: ImportedWorkoutScreen(
            routine: routine,
            day: day,
            history: history,
          ),
        ),
      );

      expect(find.text('Ejercicio 1 de 2'), findsOneWidget);
      expect(find.text('Remo'), findsNothing);
      expect(find.text('20 kg × 9 reps'), findsOneWidget);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '22,5');
      await tester.pump();
      expect(find.text('02:00'), findsNothing);

      await tester.enterText(fields.at(1), '8');
      await tester.pump();
      expect(find.text('02:00'), findsOneWidget);
      expect(find.text('Press · Serie 1'), findsOneWidget);
      await tester.tap(find.text('Completar serie'));
      await tester.pump();
      expect(find.text('Serie 2 de 2'), findsOneWidget);
      expect(find.text('1/2 hechas'), findsOneWidget);
      expect(find.text('Press · Serie 1'), findsOneWidget);
      await tester.tap(find.text('Omitir'));
      await tester.pump();
      expect(find.text('Press · Serie 1'), findsNothing);

      await tester.tap(find.text('Siguiente ejercicio'));
      await tester.pumpAndSettle();
      expect(find.text('Ejercicio 2 de 2'), findsOneWidget);
      expect(find.text('Remo'), findsOneWidget);
      expect(find.text('Press'), findsNothing);

      await tester.tap(find.byTooltip('Opciones de la sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar progreso'));
      await tester.pumpAndSettle();
      final draft = await LocalStorageService.getImportedDraft(
        routine.id,
        day.id,
      );
      expect(
        draft?.exercises.first.sets.first.status,
        ExerciseSetStatus.completed,
      );
      expect(draft?.exercises.first.sets.first.kg, '22,5');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          home: ImportedWorkoutScreen(
            routine: routine,
            day: day,
            history: history,
            draft: draft,
          ),
        ),
      );
      expect(find.text('Ejercicio 1 de 2'), findsOneWidget);
      expect(find.text('Serie 2 de 2'), findsOneWidget);
      expect(find.text('1/2 hechas'), findsOneWidget);
      expect(find.text('Descanso'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
