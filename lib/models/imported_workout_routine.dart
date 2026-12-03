enum RoutineImportStatus { needsReview, confirmed }

class WorkoutTargetRange {
  const WorkoutTargetRange(this.min, this.max);

  final int min;
  final int max;

  static WorkoutTargetRange? parse(String value, {int minimum = 0}) {
    final match = RegExp(
      r'^\s*(\d+)\s*(?:[-–—]\s*(\d+))?\s*$',
    ).firstMatch(value);
    if (match == null) return null;
    final min = int.tryParse(match[1]!);
    final max = int.tryParse(match[2] ?? match[1]!);
    if (min == null || max == null || min < minimum || max < min) return null;
    return WorkoutTargetRange(min, max);
  }

  static WorkoutTargetRange? parseRestSeconds(String value) {
    final match = RegExp(
      r'^\s*(.+?)\s*(min(?:utos?)?|s(?:eg(?:undos?)?)?)\.?\s*$',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) return null;
    final range = WorkoutTargetRange.parse(match[1]!, minimum: 1);
    if (range == null) return null;
    final factor = match[2]!.toLowerCase().startsWith('min') ? 60 : 1;
    if (range.max > 86400 ~/ factor) return null;
    return WorkoutTargetRange(range.min * factor, range.max * factor);
  }

  Map<String, Object> toJson() => {'min': min, 'max': max};

  factory WorkoutTargetRange.fromJson(Map<String, dynamic> json) =>
      WorkoutTargetRange(json['min'] as int, json['max'] as int);
}

class PlannedWorkoutExercise {
  const PlannedWorkoutExercise({
    required this.name,
    required this.order,
    required this.setsText,
    required this.repsText,
    required this.rirText,
    required this.restText,
    this.notes = '',
  });

  final String name;
  final int order;
  final String setsText;
  final String repsText;
  final String rirText;
  final String restText;
  final String notes;

  int? get sets {
    final count = int.tryParse(setsText.trim());
    return count != null && count > 0 && count <= 100 ? count : null;
  }

  WorkoutTargetRange? get reps =>
      WorkoutTargetRange.parse(repsText, minimum: 1);

  WorkoutTargetRange? get rir => WorkoutTargetRange.parse(
    rirText
        .replaceFirst(RegExp(r'^RIR\s*', caseSensitive: false), '')
        .replaceFirst(RegExp(r'\*+$'), ''),
  );

  WorkoutTargetRange? get restSeconds =>
      WorkoutTargetRange.parseRestSeconds(restText);

  List<String> get unresolved => [
    if (name.trim().isEmpty) 'ejercicio',
    if (sets == null) 'series',
    if (reps == null) 'repeticiones',
    if (rir == null) 'RIR',
    if (restSeconds == null) 'descanso',
  ];

  Map<String, dynamic> toJson() => {
    'name': name,
    'order': order,
    'setsText': setsText,
    'repsText': repsText,
    'rirText': rirText,
    'restText': restText,
    'notes': notes,
    'sets': sets,
    'reps': reps?.toJson(),
    'rir': rir?.toJson(),
    'restSeconds': restSeconds?.toJson(),
  };

  factory PlannedWorkoutExercise.fromJson(Map<String, dynamic> json) =>
      PlannedWorkoutExercise(
        name: json['name'] as String,
        order: json['order'] as int,
        setsText: json['setsText'] as String,
        repsText: json['repsText'] as String,
        rirText: json['rirText'] as String,
        restText: json['restText'] as String,
        notes: json['notes'] as String? ?? '',
      );
}

class PlannedWorkoutDay {
  const PlannedWorkoutDay({
    required this.ordinal,
    required this.name,
    required this.exercises,
    this.weekday,
  });

  final int ordinal;
  final String name;
  final String? weekday;
  final List<PlannedWorkoutExercise> exercises;

  String get id => 'day-$ordinal';
  int get effectiveSets =>
      exercises.fold(0, (total, exercise) => total + (exercise.sets ?? 0));

  Map<String, dynamic> toJson() => {
    'ordinal': ordinal,
    'name': name,
    'weekday': weekday,
    'exercises': exercises.map((exercise) => exercise.toJson()).toList(),
  };

  factory PlannedWorkoutDay.fromJson(Map<String, dynamic> json) =>
      PlannedWorkoutDay(
        ordinal: json['ordinal'] as int,
        name: json['name'] as String,
        weekday: json['weekday'] as String?,
        exercises: (json['exercises'] as List)
            .cast<Map<String, dynamic>>()
            .map(PlannedWorkoutExercise.fromJson)
            .toList(),
      );
}

class ImportedWorkoutRoutine {
  const ImportedWorkoutRoutine({
    required this.id,
    required this.name,
    required this.documentName,
    required this.documentHash,
    required this.days,
    this.templateVersion,
    this.status = RoutineImportStatus.needsReview,
  });

  static const schemaVersion = 1;

  final String id;
  final String name;
  final String documentName;
  final String documentHash;
  final List<PlannedWorkoutDay> days;
  final int? templateVersion;
  final RoutineImportStatus status;

  int get effectiveSets =>
      days.fold(0, (total, day) => total + day.effectiveSets);

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'id': id,
    'name': name,
    'documentName': documentName,
    'documentHash': documentHash,
    'templateVersion': templateVersion,
    'status': status.name,
    'days': days.map((day) => day.toJson()).toList(),
  };

  factory ImportedWorkoutRoutine.fromJson(Map<String, dynamic> json) {
    if (json['schemaVersion'] != schemaVersion) {
      throw const FormatException('Versión de rutina incompatible.');
    }
    return ImportedWorkoutRoutine(
      id: json['id'] as String,
      name: json['name'] as String,
      documentName: json['documentName'] as String,
      documentHash: json['documentHash'] as String,
      templateVersion: json['templateVersion'] as int?,
      status: RoutineImportStatus.values.byName(json['status'] as String),
      days: (json['days'] as List)
          .cast<Map<String, dynamic>>()
          .map(PlannedWorkoutDay.fromJson)
          .toList(),
    );
  }
}
