import '../models/imported_workout_routine.dart';

class WorkoutPdfParseResult {
  const WorkoutPdfParseResult(this.days, this.warnings, this.templateVersion);

  final List<PlannedWorkoutDay> days;
  final List<String> warnings;
  final int? templateVersion;
}

class WorkoutPdfParser {
  static const templateMarker = 'PROYECTO-FISICO-RUTINA';

  static const _weekdays =
      'lunes|martes|miércoles|miercoles|jueves|viernes|sábado|sabado|domingo';
  static final _day = RegExp(
    '^\\s*(?:($_weekdays)\\s*[:·–—|-]\\s*)?d[ií]a\\s+(\\d+)\\b[\\s:·–—|-]*(.*)\$',
    caseSensitive: false,
  );
  static final _weekdayInTitle = RegExp(
    '\\b($_weekdays)\\b',
    caseSensitive: false,
  );
  static final _tableSeparator = RegExp(r'\s*\|\s*|\t+| {2,}');
  static final _wrappedSeriesHeader = RegExp(
    r'^Serie[ \t]*\r?\n[ \t]*(Ejercicios?(?: {2,}|\t+))s(?= {2,}|\t+)',
    caseSensitive: false,
    multiLine: true,
  );
  static final _daySeriesTotal = RegExp(
    r'\s*[·:–—-]\s*\d+\s+series(?:\s+efectivas)?\s*$',
    caseSensitive: false,
  );
  static final _pageFooter = RegExp(
    r'^rutina de entrenamiento\s+\d+$',
    caseSensitive: false,
  );
  static final _rirFootnote = RegExp(r'^\*\s*RIR\b', caseSensitive: false);
  static final _warmup = RegExp(
    r'\b(aproximaci[oó]n|calentamiento)\b',
    caseSensitive: false,
  );
  static final _section = RegExp(
    r'^(?:notas?|ejemplos?|progresi[oó]n|indicaciones|instrucciones|'
    r'descanso(?: semanal)?|series de aproximaci[oó]n|calentamiento|'
    r'total(?: de)?\s+series|enfriamiento)\b',
    caseSensitive: false,
  );
  static final _compact = RegExp(
    r'^(.+?)\s+(\d+\*?|[-–—])\s+'
    r'(\d+(?:\s*[-–—]\s*\d+)?(?:\s+(?:por lado|c/lado))?|[-–—])\s+'
    r'((?:RIR\s*)?\d+(?:\s*[-–—]\s*\d+)?\*?|[-–—])\s+'
    r'(\d+(?:\s*[-–—]\s*\d+)?\s*(?:min(?:utos?)?|s(?:eg(?:undos?)?)?)\.?|[-–—])'
    r'(?:\s+(.*))?$',
    caseSensitive: false,
  );

  WorkoutPdfParseResult parse(String text) {
    if (text.trim().isEmpty) {
      throw const FormatException(
        'El PDF no contiene texto extraíble. Los documentos escaneados requieren OCR.',
      );
    }
    final versionMatch = RegExp(
      '^\\s*$templateMarker\\s+v(\\d+)\\s*\$',
      caseSensitive: false,
      multiLine: true,
    ).firstMatch(text);
    final version = int.tryParse(versionMatch?[1] ?? '');
    if (versionMatch != null && version != 1) {
      throw const FormatException(
        'La versión de la plantilla PDF no es compatible.',
      );
    }

    final days = <int, PlannedWorkoutDay>{};
    final weekdayByDay = <int, String>{};
    final warnings = <String>[];
    PlannedWorkoutDay? current;
    List<String>? columns;
    var tableOpen = false;

    final normalizedText = text.replaceAllMapped(
      _wrappedSeriesHeader,
      (match) => '${match[1]}Series',
    );
    for (final raw in normalizedText.split(RegExp(r'\r\n?|\n'))) {
      final line = raw.replaceAll('\u00a0', ' ').trim();
      if (line.isEmpty || RegExp(r'^[-|: ]+$').hasMatch(line)) continue;
      final heading = _day.firstMatch(line);
      if (heading != null) {
        final ordinal = int.tryParse(heading[2]!);
        if (ordinal == null || ordinal < 1) continue;
        final title = heading[3]!.replaceAll(_tableSeparator, ' ').trim();
        if (RegExp(r'\bdescanso\b', caseSensitive: false).hasMatch(title)) {
          current = null;
          tableOpen = false;
          continue;
        }
        final weekday = heading[1] ?? _weekdayInTitle.firstMatch(title)?[0];
        if (weekday != null) weekdayByDay[ordinal] = weekday;
        current = days.putIfAbsent(
          ordinal,
          () => PlannedWorkoutDay(
            ordinal: ordinal,
            name: title
                .replaceFirst(_daySeriesTotal, '')
                .replaceAll(_weekdayInTitle, '')
                .replaceAll(RegExp(r'^[\s():·–—|-]+|[\s():·–—|-]+$'), ''),
            weekday: weekday,
            exercises: [],
          ),
        );
        tableOpen = false;
        continue;
      }
      if (_pageFooter.hasMatch(line)) {
        current = null;
        tableOpen = false;
        continue;
      }
      if (current == null || _rirFootnote.hasMatch(line)) continue;
      final cells = line
          .replaceFirst(RegExp(r'^\|'), '')
          .replaceFirst(RegExp(r'\|$'), '')
          .split(_tableSeparator)
          .map((cell) => cell.trim())
          .toList();
      final header = _header(cells, line);
      if (header != null) {
        columns = header;
        tableOpen = header.contains('sets');
        continue;
      }
      if ((_section.hasMatch(line) && cells.length <= 1) ||
          _section.firstMatch(cells.first)?[0] == cells.first) {
        tableOpen = false;
        continue;
      }
      if (!tableOpen) continue;
      final values = <String, String>{};
      final fields = columns!;
      if (cells.length == fields.length ||
          fields.last == 'notes' && cells.length == fields.length - 1) {
        for (final (i, cell) in cells.indexed) {
          values[fields[i]] = cell;
        }
      } else {
        final match = _compact.firstMatch(line);
        if (match != null &&
            fields.take(5).join(',') == 'name,sets,reps,rir,rest') {
          for (final (i, key) in const [
            'name',
            'sets',
            'reps',
            'rir',
            'rest',
            'notes',
          ].indexed) {
            values[key] = match[i + 1] ?? '';
          }
        }
      }

      final name = (values['name'] ?? '').replaceFirst(
        RegExp(r'^\d+[.)]\s+'),
        '',
      );
      final setsText = values['sets'] ?? '';
      if (_warmup.hasMatch(name) || _warmup.hasMatch(setsText)) continue;
      if (name.isEmpty || !_looksLikeExercise(name)) {
        warnings.add('Día ${current.ordinal}, fila sin interpretar: $line');
        continue;
      }
      current.exercises.add(
        PlannedWorkoutExercise(
          name: name,
          order: current.exercises.length + 1,
          setsText: setsText,
          repsText: values['reps'] ?? '',
          rirText: values['rir'] ?? '',
          restText: values['rest'] ?? '',
          notes: values['notes'] ?? '',
        ),
      );
    }

    final result = <PlannedWorkoutDay>[];
    for (final day in days.values) {
      if (day.exercises.isEmpty) continue;
      result.add(
        PlannedWorkoutDay(
          ordinal: day.ordinal,
          name: day.name,
          weekday: weekdayByDay[day.ordinal],
          exercises: day.exercises,
        ),
      );
    }
    if (result.isEmpty) {
      throw const FormatException(
        'No se ha reconocido una tabla de ejercicios asociada a un día de entrenamiento.',
      );
    }
    for (final day in days.values) {
      if (day.exercises.isEmpty) {
        warnings.add(
          'No se encontraron ejercicios para el día ${day.ordinal}.',
        );
      }
    }
    result.sort((a, b) => a.ordinal.compareTo(b.ordinal));
    return WorkoutPdfParseResult(result, warnings, version);
  }

  List<String>? _header(List<String> cells, String line) {
    final fields = cells.map((cell) {
      final label = cell.toLowerCase();
      if (RegExp(r'^ejercicios?(?:\s|$)').hasMatch(label)) return 'name';
      if (_warmup.hasMatch(label)) return 'warmup';
      if (RegExp(r'^series?(?:\s|$)').hasMatch(label)) return 'sets';
      if (const ['#', 'orden', 'n.º', 'nº', 'n°'].contains(label)) {
        return 'order';
      }
      if (RegExp(r'^rep(?:s\.?|eticiones)?(?:\s|$)').hasMatch(label)) {
        return 'reps';
      }
      if (RegExp(r'^rir(?:\s|$)').hasMatch(label)) return 'rir';
      if (RegExp(r'^descanso(?:\s|$)').hasMatch(label)) return 'rest';
      if (RegExp(r'^(?:notas?|observaciones)(?:\s|$)').hasMatch(label)) {
        return 'notes';
      }
      return '';
    }).toList();
    if (fields.contains('name') &&
        (fields.contains('sets') || fields.contains('warmup')) &&
        fields.contains('reps') &&
        fields.toSet().length == fields.length) {
      return fields;
    }
    if (RegExp(
      r'^ejercicio\s+series(?:\s+efectivas)?\s+(?:reps\.?|repeticiones)\s+rir\s+descanso(?:\s+(?:notas?|observaciones))?$',
      caseSensitive: false,
    ).hasMatch(line)) {
      return ['name', 'sets', 'reps', 'rir', 'rest', 'notes'];
    }
    return null;
  }

  bool _looksLikeExercise(String name) =>
      RegExp(r'[a-záéíóúñ]', caseSensitive: false).hasMatch(name) &&
      !_section.hasMatch(name) &&
      !RegExp(
        r'^(?:ejercicio|objetivo|semana|página|si|cuando|para|haz|usa|realiza|'
        r'por ejemplo|mant[eé]n|sube|baja|al completar|descansa)\b',
        caseSensitive: false,
      ).hasMatch(name);
}
