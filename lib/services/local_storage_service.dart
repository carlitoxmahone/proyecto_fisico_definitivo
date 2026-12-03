import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/imported_workout_draft.dart';
import '../models/imported_workout_routine.dart';
import '../models/saved_habits_summary.dart';
import '../models/saved_workout_summary.dart';
import '../models/training_profile.dart';
import '../models/user_assessment_data.dart';

class LocalStorageService {
  static const _routinesKey = 'imported_workout_routines';
  static Future<void> _pendingWrite = Future<void>.value();

  static Future<T> _write<T>(Future<T> Function(SharedPreferences) action) {
    final result = _pendingWrite.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      return action(prefs);
    });
    _pendingWrite = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  static Future<void> _store(
    SharedPreferences prefs,
    String key,
    Object value,
  ) async {
    if (!await prefs.setString(key, jsonEncode(value))) {
      throw StateError(
        'No se pudieron guardar los datos en el almacenamiento local.',
      );
    }
  }

  static const _lastWorkoutKey = 'last_workout_summary';
  static const _workoutHistoryKey = 'workout_history';
  static const _sessionPrefix = 'workout_session:';
  static const _lastHabitsKey = 'last_habits_summary';
  static const _habitsHistoryKey = 'habits_history';
  static const _trainingProfileKey = 'training_profile';

  static const _assessmentKey = 'user_assessment';

  static Future<void> saveAssessment(UserAssessmentData data) =>
      _write((prefs) => _store(prefs, _assessmentKey, data.toJson()));

  static Future<UserAssessmentData?> getSavedAssessment() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getString(_assessmentKey);
    if (raw == null) return null;
    return UserAssessmentData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  static Future<void> saveTrainingProfile(TrainingProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_trainingProfileKey, jsonEncode(profile.toJson()));
  }

  static Future<TrainingProfile> getTrainingProfile() async {
    return await getSavedTrainingProfile() ?? TrainingProfile.defaultProfile;
  }

  static Future<TrainingProfile?> getSavedTrainingProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final rawJson = prefs.getString(_trainingProfileKey);
    if (rawJson == null) return null;

    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return null;

    return TrainingProfile.fromJson(decoded);
  }

  static Future<void> saveLastWorkout(SavedWorkoutSummary summary) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastWorkoutKey, jsonEncode(summary.toJson()));
  }

  static Future<void> saveWorkoutToHistory(SavedWorkoutSummary summary) =>
      _write((prefs) => _saveWorkout(prefs, summary));

  static Future<void> _saveWorkout(
    SharedPreferences prefs,
    SavedWorkoutSummary summary,
  ) async {
    if (summary.sessionId case final id?) {
      final key = '$_sessionPrefix$id';
      if (!prefs.containsKey(key)) await _store(prefs, key, summary.toJson());
      return;
    }
    await _store(prefs, _workoutHistoryKey, [
      summary.toJson(),
      ..._legacyWorkoutHistory(prefs).map((item) => item.toJson()),
    ]);
  }

  static Future<SavedWorkoutSummary?> getLastWorkout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final lastInHistory = _workoutHistory(prefs).firstOrNull;
    final rawJson = prefs.getString(_lastWorkoutKey);
    if (rawJson == null) return lastInHistory;
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return lastInHistory;
    final legacy = SavedWorkoutSummary.fromJson(decoded);
    final legacyDate = DateTime.tryParse(
      legacy.savedAtIso ?? legacy.savedAtText,
    );
    final historyDate = DateTime.tryParse(
      lastInHistory?.savedAtIso ?? lastInHistory?.savedAtText ?? '',
    );
    if (legacyDate != null &&
        historyDate != null &&
        legacyDate.isAfter(historyDate)) {
      return legacy;
    }
    return lastInHistory ?? legacy;
  }

  static List<SavedWorkoutSummary> _workoutHistory(SharedPreferences prefs) {
    final sessions = [
      for (final key in prefs.getKeys())
        if (key.startsWith(_sessionPrefix))
          SavedWorkoutSummary.fromJson(
            jsonDecode(prefs.getString(key)!) as Map<String, dynamic>,
          ),
    ];
    sessions.sort((a, b) {
      final dateOrder = (b.savedAtIso ?? b.savedAtText).compareTo(
        a.savedAtIso ?? a.savedAtText,
      );
      return dateOrder != 0
          ? dateOrder
          : (b.sessionId ?? '').compareTo(a.sessionId ?? '');
    });
    return [...sessions, ..._legacyWorkoutHistory(prefs)];
  }

  static List<SavedWorkoutSummary> _legacyWorkoutHistory(
    SharedPreferences prefs,
  ) {
    final rawJson = prefs.getString(_workoutHistoryKey);
    if (rawJson == null) return [];
    final decoded = jsonDecode(rawJson) as List;
    return decoded
        .cast<Map<String, dynamic>>()
        .map(SavedWorkoutSummary.fromJson)
        .toList();
  }

  static Future<List<SavedWorkoutSummary>> getWorkoutHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return _workoutHistory(prefs);
  }

  static Future<ImportedRoutineLibrary> getImportedRoutines() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return _routineLibrary(prefs);
  }

  static ImportedRoutineLibrary _routineLibrary(SharedPreferences prefs) {
    final raw = prefs.getString(_routinesKey);
    if (raw == null) return const ImportedRoutineLibrary([], null);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return ImportedRoutineLibrary(
      (json['routines'] as List)
          .cast<Map<String, dynamic>>()
          .map(ImportedWorkoutRoutine.fromJson)
          .toList(),
      json['activeId'] as String?,
    );
  }

  static Future<ImportedWorkoutRoutine?> saveImportedRoutine(
    ImportedWorkoutRoutine routine, {
    String? replaceId,
  }) => _write((prefs) async {
    if (routine.status != RoutineImportStatus.confirmed) {
      throw StateError('Revisa la rutina antes de guardarla.');
    }
    final library = _routineLibrary(prefs);
    final duplicates = library.routines.where(
      (item) =>
          item.id == routine.id ||
          item.documentHash == routine.documentHash ||
          item.name.trim().toLowerCase() == routine.name.trim().toLowerCase(),
    );
    final conflict = duplicates
        .where((item) => item.id != replaceId)
        .firstOrNull;
    if (conflict != null) return conflict;
    if (replaceId != null && !duplicates.any((item) => item.id == replaceId)) {
      throw StateError('La rutina seleccionada para reemplazar ha cambiado.');
    }
    final saved = ImportedWorkoutRoutine(
      id: replaceId ?? routine.id,
      name: routine.name,
      documentName: routine.documentName,
      documentHash: routine.documentHash,
      days: routine.days,
      status: routine.status,
      templateVersion: routine.templateVersion,
    );
    await _store(
      prefs,
      _routinesKey,
      ImportedRoutineLibrary([
        ...library.routines.where((item) => item.id != replaceId),
        saved,
      ], saved.id).toJson(),
    );
    return null;
  });

  static Future<void> setActiveRoutine(String id) => _write((prefs) async {
    final library = _routineLibrary(prefs);
    if (!library.routines.any((routine) => routine.id == id)) {
      throw StateError('La rutina no está guardada.');
    }
    await _store(
      prefs,
      _routinesKey,
      ImportedRoutineLibrary(library.routines, id).toJson(),
    );
  });

  static String _draftKey(String routineId, String dayId) =>
      'imported_workout_draft:$routineId:$dayId';

  static Future<ImportedWorkoutDraft?> getImportedDraft(
    String routineId,
    String dayId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getString(_draftKey(routineId, dayId));
    if (raw == null) return null;
    final draft = ImportedWorkoutDraft.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    final alreadyFinished = prefs.containsKey(
      '$_sessionPrefix${draft.sessionId}',
    );
    return alreadyFinished ? null : draft;
  }

  static Future<void> saveImportedDraft(
    String routineId,
    ImportedWorkoutDraft draft,
  ) => _write(
    (prefs) =>
        _store(prefs, _draftKey(routineId, draft.day.id), draft.toJson()),
  );

  static Future<void> finishImportedWorkout(SavedWorkoutSummary session) =>
      _write((prefs) async {
        await _saveWorkout(prefs, session);
        final key = _draftKey(session.routineId!, session.dayId!);
        final raw = prefs.getString(key);
        if (raw == null) return;
        final draft = ImportedWorkoutDraft.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        if (draft.sessionId == session.sessionId) await prefs.remove(key);
      });

  static Future<void> saveLastHabits(SavedHabitsSummary summary) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastHabitsKey, jsonEncode(summary.toJson()));
  }

  static Future<void> saveHabitsToHistory(SavedHabitsSummary summary) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await getHabitsHistory();
    final updatedHistory = [summary, ...history].take(30).toList();

    await prefs.setString(
      _habitsHistoryKey,
      jsonEncode(updatedHistory.map((item) => item.toJson()).toList()),
    );
    debugPrint('Historial hábitos guardado: ${updatedHistory.length}');
  }

  static Future<SavedHabitsSummary?> getLastHabits() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final rawJson = prefs.getString(_lastHabitsKey);
    if (rawJson == null) return null;

    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return null;

    return SavedHabitsSummary.fromJson(decoded);
  }

  static Future<List<SavedHabitsSummary>> getHabitsHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final rawJson = prefs.getString(_habitsHistoryKey);
    if (rawJson == null) {
      debugPrint('Historial hábitos leído: 0');
      return [];
    }

    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      debugPrint('Historial hábitos leído: 0');
      return [];
    }

    final history = decoded
        .whereType<Map<String, dynamic>>()
        .map(SavedHabitsSummary.fromJson)
        .toList();
    debugPrint('Historial hábitos leído: ${history.length}');
    return history;
  }
}

class ImportedRoutineLibrary {
  const ImportedRoutineLibrary(this.routines, this.activeId);

  final List<ImportedWorkoutRoutine> routines;
  final String? activeId;

  Map<String, dynamic> toJson() => {
    'routines': routines.map((routine) => routine.toJson()).toList(),
    'activeId': activeId,
  };
}
