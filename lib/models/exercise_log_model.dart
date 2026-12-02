import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'workout_model.dart';
import 'calorie_calculator_model.dart';

class ExerciseLog {
  final String id;
  final String libraryExerciseId;
  final String exerciseName;
  final String? category;
  final List<String> primaryMuscles;
  final DateTime loggedAt;
  final int? sets;
  final int? reps;
  final double? weight;
  final double? distance;
  final double? durationMinutes;
  final String entryType;
  final int? steps;
  final String? dateKey;

  ExerciseLog({
    required this.id,
    required this.libraryExerciseId,
    required this.exerciseName,
    this.category,
    this.primaryMuscles = const [],
    required this.loggedAt,
    this.sets,
    this.reps,
    this.weight,
    this.distance,
    this.durationMinutes,
    this.entryType = 'exercise',
    this.steps,
    this.dateKey,
  });

  bool get isDailySteps => entryType == 'daily_steps';

  Map<String, dynamic> toMap() {
    return {
      'libraryExerciseId': libraryExerciseId,
      'exerciseName': exerciseName,
      'category': category,
      'primaryMuscles': primaryMuscles,
      'loggedAt': Timestamp.fromDate(loggedAt),
      'sets': sets,
      'reps': reps,
      'weight': weight,
      'distance': distance,
      'durationMinutes': durationMinutes,
      'entryType': entryType,
      'steps': steps,
      'dateKey': dateKey,
    };
  }

  factory ExerciseLog.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    final ts = data['loggedAt'];
    return ExerciseLog(
      id: doc.id,
      libraryExerciseId: (data['libraryExerciseId'] as String?) ?? '',
      exerciseName: (data['exerciseName'] as String?) ?? '',
      category: data['category'] as String?,
      primaryMuscles:
          (data['primaryMuscles'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      loggedAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      sets: (data['sets'] as num?)?.toInt(),
      reps: (data['reps'] as num?)?.toInt(),
      weight: (data['weight'] as num?)?.toDouble(),
      distance: (data['distance'] as num?)?.toDouble(),
      durationMinutes: (data['durationMinutes'] as num?)?.toDouble(),
      entryType: data['entryType'] as String? ?? 'exercise',
      steps: (data['steps'] as num?)?.toInt(),
      dateKey: data['dateKey'] as String?,
    );
  }
}

abstract class ExerciseLogRepository {
  Future<List<LibraryExercise>> getExerciseLibrary();
  Future<List<ExerciseLog>> getExerciseHistory(String libraryExerciseId);
  Future<String> addExerciseLog({
    required LibraryExercise exercise,
    DateTime? loggedAt,
    int? sets,
    int? reps,
    double? weight,
    double? distance,
    double? durationMinutes,
    String? calorieProfileId,
  });
  Future<void> deleteExerciseLog(String logId);
  Future<List<ExerciseLog>> getLogsSince(DateTime cutoff);
  Future<List<ExerciseLog>> getAllLogs();

  Future<ExerciseLog?> getDailySteps(DateTime day);

  Future<ExerciseLog> saveDailySteps({
    required DateTime day,
    required int steps,
  });
}

class FirestoreExerciseLogRepository implements ExerciseLogRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _userId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('User not authenticated');
    return uid;
  }

  CollectionReference get _logsRef =>
      _firestore.collection('users').doc(_userId).collection('exercise_logs');

  @override
  Future<List<LibraryExercise>> getExerciseLibrary() async {
    return LibraryExercise.fetchLibrary();
  }

  @override
  Future<List<ExerciseLog>> getExerciseHistory(String libraryExerciseId) async {
    final snapshot = await _logsRef
        .where('libraryExerciseId', isEqualTo: libraryExerciseId)
        .orderBy('loggedAt', descending: true)
        .get();

    return snapshot.docs.map((doc) => ExerciseLog.fromFirestore(doc)).toList();
  }

  @override
  Future<String> addExerciseLog({
    required LibraryExercise exercise,
    DateTime? loggedAt,
    int? sets,
    int? reps,
    double? weight,
    double? distance,
    double? durationMinutes,
    String? calorieProfileId,
  }) async {
    final effectiveDate = loggedAt ?? DateTime.now();

    if (calorieProfileId != null &&
        !CalorieCalculator.profiles.containsKey(calorieProfileId)) {
      throw StateError('Choose a valid activity for the calorie estimate.');
    }

    if (durationMinutes != null &&
        (!durationMinutes.isFinite ||
            durationMinutes <= 0 ||
            !(durationMinutes * 60).isFinite ||
            (durationMinutes * 60).round() <= 0)) {
      throw StateError('Enter a valid duration in minutes.');
    }

    final uid = _userId;
    final userRef = _firestore.collection('users').doc(uid);
    final profile = await userRef.get();
    final storedWeight = profile.data()?['weightKg'];

    final seconds = (durationMinutes ?? 0) * 60;
    final durationSeconds =
        seconds.isFinite && seconds > 0 ? seconds.round() : 0;

    final profileId = calorieProfileId ??
        CalorieCalculator.profileIdFor(
          exerciseId: exercise.id,
          category: exercise.category,
        );

    final estimate = CalorieCalculator.estimateRoutine(
      bodyWeightKg:
          storedWeight is num ? storedWeight.toDouble() : null,
      durationSeconds: durationSeconds,
      durationBasis: 'manual_duration',
      profileIds: [profileId],
    );

    if (_auth.currentUser?.uid != uid) {
      throw StateError('The signed-in account changed.');
    }

    final docRef = await userRef.collection('exercise_logs').add({
      'libraryExerciseId': exercise.id,
      'exerciseName': exercise.name,
      'category': exercise.category,
      'primaryMuscles': exercise.primaryMuscles,
      'loggedAt': Timestamp.fromDate(effectiveDate),
      'sets': sets,
      'reps': reps,
      'weight': weight,
      'distance': distance,
      'durationMinutes': durationMinutes,
      'entryType': 'exercise',
      ...estimate,
    });

    return docRef.id;
  }

  @override
  Future<void> deleteExerciseLog(String logId) async {
    await _logsRef.doc(logId).delete();
  }

  @override
  Future<List<ExerciseLog>> getLogsSince(DateTime cutoff) async {
    final snapshot = await _logsRef
        .where('loggedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(cutoff))
        .orderBy('loggedAt', descending: true)
        .get();

    return snapshot.docs
        .map((doc) => ExerciseLog.fromFirestore(doc))
        .where((log) => !log.isDailySteps)
        .toList();
  }

  @override
  Future<List<ExerciseLog>> getAllLogs() async {
    final snapshot = await _logsRef.orderBy('loggedAt', descending: true).get();

    return snapshot.docs.map((doc) => ExerciseLog.fromFirestore(doc)).toList();
  }

  String _dateKey(DateTime day) {
    final year = day.year.toString().padLeft(4, '0');
    final month = day.month.toString().padLeft(2, '0');
    final date = day.day.toString().padLeft(2, '0');
    return '$year-$month-$date';
  }

  @override
  Future<ExerciseLog?> getDailySteps(DateTime day) async {
    final uid = _userId;

    final snapshot = await _firestore
        .collection('users')
        .doc(uid)
        .collection('exercise_logs')
        .doc('daily_steps_${_dateKey(day)}')
        .get(const GetOptions(source: Source.server));

    if (_auth.currentUser?.uid != uid) {
      throw StateError('The signed-in account changed.');
    }

    return snapshot.exists ? ExerciseLog.fromFirestore(snapshot) : null;
  }

  @override
  Future<ExerciseLog> saveDailySteps({
    required DateTime day,
    required int steps,
  }) async {
    if (steps < 0) {
      throw ArgumentError('Steps cannot be negative.');
    }

    final date = DateTime(day.year, day.month, day.day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (date.isAfter(today)) {
      throw ArgumentError('Cannot log steps for a future date.');
    }

    final uid = _userId;
    final key = _dateKey(date);
    final profile = await _firestore.collection('users').doc(uid).get();
    final storedWeight = profile.data()?['weightKg'];
    final storedHeight = profile.data()?['heightCm'];

    final estimate = CalorieCalculator.estimateSteps(
      steps: steps,
      bodyWeightKg: storedWeight is num ? storedWeight.toDouble() : null,
      heightCm: storedHeight is num ? storedHeight.toDouble() : null,
    );

    if (_auth.currentUser?.uid != uid) {
      throw StateError('The signed-in account changed.');
    }

    final log = ExerciseLog(
      id: 'daily_steps_$key',
      libraryExerciseId: '',
      exerciseName: 'Daily steps',
      loggedAt: date,
      entryType: 'daily_steps',
      steps: steps,
      dateKey: key,
    );

    await _firestore
        .collection('users')
        .doc(uid)
        .collection('exercise_logs')
        .doc(log.id)
        .set({
          ...log.toMap(),
          ...estimate,
          'updatedAt': FieldValue.serverTimestamp(),
        });

    return log;
  }
}
