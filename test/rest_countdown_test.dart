import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto_fisico_definitivo/models/exercise_set_log.dart';
import 'package:proyecto_fisico_definitivo/models/imported_workout_routine.dart';
import 'package:proyecto_fisico_definitivo/screens/imported_workout_screen.dart';
import 'package:proyecto_fisico_definitivo/services/rest_countdown.dart';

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
    'El formulario inicia el descanso de la rutina al escribir kg y reps',
    (tester) async {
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
        ],
      );
      const routine = ImportedWorkoutRoutine(
        id: 'testing',
        name: 'Rutina de prueba',
        documentName: 'prueba.pdf',
        documentHash: 'testing',
        days: [day],
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: ImportedWorkoutScreen(routine: routine, day: day, history: []),
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '22,5');
      await tester.pump();
      expect(find.textContaining('Descanso 02:'), findsNothing);

      await tester.enterText(fields.at(1), '8');
      await tester.pump();
      expect(find.text('Descanso 02:00'), findsOneWidget);
      expect(find.text('Press · Serie 1'), findsOneWidget);

      await tester.tap(find.text('Omitir'));
      await tester.pump();
      expect(find.text('Press · Serie 1'), findsNothing);

      await tester.tap(find.text('Serie 1 completada'));
      await tester.pump();
      expect(find.text('1 de 2 series completadas'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
