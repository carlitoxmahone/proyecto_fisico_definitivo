import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/exercise_set_log.dart';

class RestCountdown extends ChangeNotifier {
  RestCountdown({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const defaultSeconds = 90;

  final DateTime Function() _now;
  final _recordedSets = <Object>{};
  Timer? _timer;
  DateTime? _deadline;
  String? _seriesLabel;

  String? get seriesLabel => _seriesLabel;

  int get secondsRemaining {
    final milliseconds = _deadline?.difference(_now()).inMilliseconds ?? 0;
    return milliseconds > 0 ? (milliseconds + 999) ~/ 1000 : 0;
  }

  void record(
    Object setKey,
    ExerciseSetLog set, {
    required String exerciseName,
    required int seconds,
  }) {
    if (!set.hasWeightAndReps || !_recordedSets.add(setKey)) return;
    _timer?.cancel();
    _deadline = _now().add(Duration(seconds: seconds));
    _seriesLabel = '$exerciseName · Serie ${set.number}';
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (secondsRemaining == 0) timer.cancel();
      notifyListeners();
    });
    notifyListeners();
  }

  void dismiss() {
    _timer?.cancel();
    _deadline = null;
    _seriesLabel = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
