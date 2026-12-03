import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto_fisico_definitivo/services/workout_pdf_import_service.dart';
import 'package:proyecto_fisico_definitivo/services/workout_pdf_parser.dart';

const v3Sample = '''
Distribución semanal
Jueves: descanso
Domingo: descanso
Día 1 — Lunes — Empuje
Ejercicio | Series efectivas | Reps | RIR | Descanso | Notas
Press en máquina | 4 | 6–10 | 1–2 | 2–3 min | Técnica controlada
Press inclinado | 4 | 8–12 | 1* | 2 min |
Elevaciones laterales | 4 | 10–15 | 2 | 90–120 s |
Tríceps en polea | 4 | 10–15 | 2 | 90 s |
Press en máquina (aproximación) | 2 | 10 | 4 | 60 s |
Progresión de cargas
Press de ejemplo | 3 | 4 | 1 | 2 min |
Día 2 Tirón (martes)
Ejercicio  Series  Repeticiones  RIR  Descanso
Jalón al pecho  4  6–10  1–2  2–3 min
Remo en máquina  4  8–12  2  2 min
Face pull  4  10–15  2  90 s
Curl bíceps  4  10–15  1  90 s
Día 3 Pierna A (miércoles)
Ejercicio Series Reps RIR Descanso
Sentadilla 4 6–10 2 2–3 min
Prensa 4 8–12 2 2 min
Curl femoral 4 10–15 2 90 s
Gemelos 4 10–15 2 90 s
Día 4 Torso (viernes)
Ejercicio | Series | Reps | RIR | Descanso
Press de banca | 4 | 6–10 | 2 | 2 min
Remo en polea | 4 | 8–12 | 2 | 2 min
Jalón unilateral | 4 | 8–12 | 2 | 2 min
Elevaciones laterales | 3 | 10–15 | 2 | 90 s
Curl de bíceps | 3 | 10–15 | 1 | 90 s
Día 5 Pierna B (sábado)
Ejercicio | Series | Reps | RIR | Descanso
Peso muerto rumano | 4 | 6–10 | 2 | 2–3 min
Hip thrust | 4 | 8–12 | 2 | 2 min
Extensiones | 4 | 10–15 | 2 | 90 s
Curl femoral | 3 | 10–15 | 2 | 90 s
Gemelos | 3 | 10–15 | 2 | 90 s
''';

void main() {
  test('Reconoce el encabezado Series partido y el total en el título', () {
    final result = WorkoutPdfParser().parse('''
Día 1 · Empuje (lunes) · 5 series
Serie
Ejercicio  s  Reps.  RIR  Descanso
Press inclinado  3  6–10  1–2  2–3 min
Aperturas en máquina  2  12–15  1*  90 s
* RIR 1 habitual; anotación al pie de la tabla.
RUTINA DE ENTRENAMIENTO  1
Progresión y seguimiento
Ejercicio  Series  Reps.  RIR  Descanso
Fila de ejemplo  3  6–10  1–2  2–3 min
''');
    final day = result.days.single;
    expect(day.name, 'Empuje');
    expect(day.weekday, 'lunes');
    expect(day.effectiveSets, 5);
    expect(day.exercises.map((exercise) => exercise.name), [
      'Press inclinado',
      'Aperturas en máquina',
    ]);
    expect(day.exercises.last.rirText, '1*');
    expect(result.warnings, isEmpty);
  });

  test('Texto representativo de V3 da 84 series efectivas', () {
    final result = WorkoutPdfParser().parse(v3Sample);
    expect(result.days.map((day) => day.ordinal), [1, 2, 3, 4, 5]);
    expect(result.days.map((day) => day.weekday?.toLowerCase()), [
      'lunes',
      'martes',
      'miércoles',
      'viernes',
      'sábado',
    ]);
    expect(result.days.map((day) => day.name), [
      'Empuje',
      'Tirón',
      'Pierna A',
      'Torso',
      'Pierna B',
    ]);
    expect(result.days.map((day) => day.effectiveSets), [16, 16, 16, 18, 18]);
    expect(
      result.days.fold<int>(0, (total, day) => total + day.effectiveSets),
      84,
    );
    expect(result.warnings, isEmpty);
    final first = result.days.first.exercises;
    expect(first.map((exercise) => exercise.name), [
      'Press en máquina',
      'Press inclinado',
      'Elevaciones laterales',
      'Tríceps en polea',
    ]);
    expect(first[0].reps?.toJson(), {'min': 6, 'max': 10});
    expect(first[0].rir?.toJson(), {'min': 1, 'max': 2});
    expect(first[0].restSeconds?.toJson(), {'min': 120, 'max': 180});
    expect(first[1].rirText, '1*');
    expect(first[1].rir?.min, 1);
    expect(first[2].restSeconds?.toJson(), {'min': 90, 'max': 120});
  });

  test(
    'Requiere tabla, conserva campos ambiguos y avisa sobre filas ilegibles',
    () {
      final result = WorkoutPdfParser().parse('''
PROYECTO-FISICO-RUTINA v1
Día 1 Empuje
Haz press con 3 series y 10 repeticiones.
Ejercicio | Series | Reps | RIR | Descanso
Tríceps | según tolerancia | 10–15 | | 90
fila partida sin columnas
Notas: el peso se elige con la técnica
Ejemplo de remo | 4 | 10 | 1 | 2 min
''');
      expect(result.templateVersion, 1);
      final exercise = result.days.single.exercises.single;
      expect(exercise.name, 'Tríceps');
      expect(exercise.sets, isNull);
      expect(exercise.setsText, 'según tolerancia');
      expect(exercise.unresolved, ['series', 'RIR', 'descanso']);
      expect(result.warnings.single, contains('fila partida'));
    },
  );

  test('Distingue plantilla futura desconocida y PDF sin estructura', () {
    final parser = WorkoutPdfParser();
    expect(
      () => parser.parse('PROYECTO-FISICO-RUTINA v2\n$v3Sample'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'mensaje',
          contains('versión'),
        ),
      ),
    );
    expect(
      () => parser.parse('Día 1 Empuje\nPress 4 10 2 2 min'),
      throwsFormatException,
    );
  });

  test(
    'Rechaza archivo inválido y PDF sin texto antes de crear rutina',
    () async {
      final importer = WorkoutPdfImportService(
        extractText: (_) async => '  \n ',
      );
      await expectLater(
        importer.read('roto.pdf', Uint8List(20)),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'mensaje',
            contains('válido'),
          ),
        ),
      );
      await expectLater(
        importer.read(
          'escaneado.pdf',
          Uint8List.fromList('%PDF-1.7'.codeUnits),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'mensaje',
            contains('texto extraíble'),
          ),
        ),
      );
    },
  );
}
