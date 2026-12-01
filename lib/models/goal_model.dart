import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'exercise_log_model.dart';

// #########################
// -------- Models ---------
// #########################

enum GoalFrequency {
  once,
  daily,
  weekly;

  static GoalFrequency fromString(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'daily':
        return GoalFrequency.daily;
      case 'weekly':
        return GoalFrequency.weekly;
      case 'once':
      default:
        return GoalFrequency.once;
    }
  }
}

// Goal model contract
abstract class Goal {
  final String id;
  final String title;
  final DateTime dueDate;
  final GoalFrequency frequency;

  const Goal({
    required this.id,
    required this.title,
    required this.dueDate,
    required this.frequency,
  });

  bool get isCompleted;
  bool get isRepeating => frequency != GoalFrequency.once;
}

// Concrete Metric goal implementation
// e.g. run 10 miles, benchpress 200 pounds
class MetricGoal extends Goal {
  final String libraryExerciseId;
  final double targetValue;
  final double currentValue;
  final String unit;

  const MetricGoal({
    required super.id,
    required super.title,
    required super.dueDate,
    required super.frequency,
    required this.libraryExerciseId,
    required this.targetValue,
    this.currentValue = 0.0,
    required this.unit,
  });

  @override
  bool get isCompleted => currentValue >= targetValue;
}

// Concrete Habit goal implementation
// e.g. Run once a week, Walk 10,000 steps a day
class HabitGoal extends Goal {
  @override
  final bool isCompleted;
  final DateTime? completedAt;

  const HabitGoal({
    required super.id,
    required super.title,
    required super.dueDate,
    required super.frequency,
    this.isCompleted = false,
    this.completedAt,
  });

  HabitGoal copyWith({
    String? title,
    DateTime? dueDate,
    GoalFrequency? frequency,
    bool? isCompleted,
    DateTime? completedAt,
  }) {
    return HabitGoal(
      id: id,
      title: title ?? this.title,
      dueDate: dueDate ?? this.dueDate,
      frequency: frequency ?? this.frequency,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

// #####################################
// ---------- Repositories -------------
// #####################################

abstract class GoalsRepository {
  Future<List<MetricGoal>> fetchMetricGoals();
  Future<List<HabitGoal>> fetchHabitGoals();
  Future<void> updateHabitStatus(String id, bool isCompleted);

  Future<String> addMetricGoal({
    required String libraryExerciseId,
    required String title,
    required double targetValue,
    required String unit,
    required DateTime dueDate,
    GoalFrequency frequency = GoalFrequency.weekly,
  });

  Future<String> addHabitGoal({
    required String title,
    required GoalFrequency frequency,
    required DateTime dueDate,
  });

  Future<void> deleteMetricGoal(String id);
  Future<void> deleteHabitGoal(String id);
}

class FirestoreGoalsRepository implements GoalsRepository {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final ExerciseLogRepository _logRepo;

  FirestoreGoalsRepository(this._logRepo);

  String get _userId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('User not authenticated');
    return uid;
  }

  CollectionReference get _goalsRef =>
      _firestore.collection('users').doc(_userId).collection('goals');

  DateTime _windowStartFor(GoalFrequency frequency, DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    switch (frequency) {
      case GoalFrequency.daily:
        return todayStart;
      case GoalFrequency.weekly:
        return todayStart.subtract(const Duration(days: 6));
      case GoalFrequency.once:
        return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  DateTime _nextDueDate(
    DateTime currentDue,
    GoalFrequency frequency,
    DateTime now,
  ) {
    var next = currentDue;
    while (next.isBefore(now)) {
      if (frequency == GoalFrequency.daily) {
        next = next.add(const Duration(days: 1));
      } else if (frequency == GoalFrequency.weekly) {
        next = next.add(const Duration(days: 7));
      } else {
        break;
      }
    }
    return next;
  }

  @override
  Future<List<MetricGoal>> fetchMetricGoals() async {
    final snapshot = await _goalsRef.where('type', isEqualTo: 'metric').get();
    final now = DateTime.now();

    // Fetch last 7 days once; filter per-goal window in memory
    final recentLogs = await _logRepo.getLogsSince(
      now.subtract(const Duration(days: 7)),
    );

    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final libraryExerciseId = data['libraryExerciseId'] as String? ?? '';
      final unit = data['unit'] as String? ?? 'lbs';
      final frequency = GoalFrequency.fromString(data['frequency'] as String?);
      final rawDueDate = (data['dueDate'] as Timestamp?)?.toDate() ?? now;
      final effectiveDueDate = _nextDueDate(rawDueDate, frequency, now);

      final windowStart = _windowStartFor(frequency, now);
      final scopedLogs = frequency == GoalFrequency.once
          ? recentLogs
          : recentLogs.where((l) => !l.loggedAt.isBefore(windowStart)).toList();

      return MetricGoal(
        id: doc.id,
        title: data['title'] as String? ?? '',
        dueDate: effectiveDueDate,
        frequency: frequency,
        libraryExerciseId: libraryExerciseId,
        targetValue: (data['targetValue'] as num?)?.toDouble() ?? 0.0,
        currentValue: _calculateProgress(libraryExerciseId, unit, scopedLogs),
        unit: unit,
      );
    }).toList();
  }

  double _calculateProgress(
    String libraryExerciseId,
    String unit,
    List<ExerciseLog> logs,
  ) {
    final matching = logs.where(
      (log) => log.libraryExerciseId == libraryExerciseId,
    );

    final normalizedUnit = unit.trim().toLowerCase();
    double total = 0.0;

    for (final log in matching) {
      if (normalizedUnit == 'reps' || normalizedUnit == 'rep') {
        total += (log.reps ?? 0) * (log.sets ?? 1);
      } else if (normalizedUnit == 'sets' || normalizedUnit == 'set') {
        total += (log.sets ?? 0);
      } else if (normalizedUnit == 'miles' ||
          normalizedUnit == 'km' ||
          normalizedUnit == 'distance') {
        total += (log.distance ?? 0.0);
      } else if (normalizedUnit == 'mins' ||
          normalizedUnit == 'minutes' ||
          normalizedUnit == 'min') {
        total += (log.durationMinutes ?? 0.0);
      } else {
        final sets = log.sets ?? 1;
        final reps = log.reps ?? 1;
        total += (log.weight ?? 0.0) * sets * reps;
      }
    }
    return total;
  }

  @override
  Future<List<HabitGoal>> fetchHabitGoals() async {
    final snapshot = await _goalsRef.where('type', isEqualTo: 'habit').get();
    final now = DateTime.now();

    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final completedAt = (data['lastCompletedDate'] as Timestamp?)?.toDate();
      final frequency = GoalFrequency.fromString(data['frequency'] as String?);
      final rawDueDate = (data['dueDate'] as Timestamp?)?.toDate() ?? now;
      final effectiveDueDate = _nextDueDate(rawDueDate, frequency, now);

      var isCompleted = data['isCompleted'] as bool? ?? false;

      // Auto-reset repeating habits if completed in a prior daily/weekly cycle
      if (isCompleted &&
          frequency != GoalFrequency.once &&
          completedAt != null) {
        final cycleStart = _windowStartFor(frequency, now);
        if (completedAt.isBefore(cycleStart)) {
          isCompleted = false;
        }
      }

      return HabitGoal(
        id: doc.id,
        title: data['title'] as String? ?? '',
        dueDate: effectiveDueDate,
        frequency: frequency,
        isCompleted: isCompleted,
        completedAt: completedAt,
      );
    }).toList();
  }

  @override
  Future<void> updateHabitStatus(String id, bool isCompleted) async {
    await _goalsRef.doc(id).update({
      'isCompleted': isCompleted,
      'lastCompletedDate': isCompleted ? FieldValue.serverTimestamp() : null,
    });
  }

  @override
  Future<String> addMetricGoal({
    required String libraryExerciseId,
    required String title,
    required double targetValue,
    required String unit,
    required DateTime dueDate,
    GoalFrequency frequency = GoalFrequency.weekly,
  }) async {
    final docRef = await _goalsRef.add({
      'libraryExerciseId': libraryExerciseId,
      'type': 'metric',
      'title': title,
      'targetValue': targetValue,
      'unit': unit,
      'dueDate': Timestamp.fromDate(dueDate),
      'frequency': frequency.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  @override
  Future<String> addHabitGoal({
    required String title,
    required GoalFrequency frequency,
    required DateTime dueDate,
  }) async {
    final docRef = await _goalsRef.add({
      'type': 'habit',
      'title': title,
      'isCompleted': false,
      'frequency': frequency.name,
      'dueDate': Timestamp.fromDate(dueDate),
      'lastCompletedDate': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return docRef.id;
  }

  @override
  Future<void> deleteMetricGoal(String id) async {
    try {
      await _goalsRef.doc(id).delete();
    } catch (e) {
      throw Exception('Failed to delete metric goal: $e');
    }
  }

  @override
  Future<void> deleteHabitGoal(String id) async {
    try {
      await _goalsRef.doc(id).delete();
    } catch (e) {
      throw Exception('Failed to delete habit goal: $e');
    }
  }
}

// --- Mock Repository ---
class MockGoalsRepository implements GoalsRepository {
  @override
  Future<List<MetricGoal>> fetchMetricGoals() async {
    await Future.delayed(const Duration(seconds: 1));
    final now = DateTime.now();
    return [
      MetricGoal(
        id: 'm1',
        title: 'Barbell Bench Press - Medium Grip',
        dueDate: DateTime(now.year, now.month, now.day, 23, 59),
        frequency: GoalFrequency.daily,
        libraryExerciseId: 'Barbell_Bench_Press_-_Medium_Grip',
        targetValue: 5000.0,
        currentValue: 2750.0,
        unit: 'lbs',
      ),
      MetricGoal(
        id: 'm2',
        title: '3/4 Sit-Up',
        dueDate: DateTime(now.year, now.month, now.day + 6, 23, 59),
        frequency: GoalFrequency.weekly,
        libraryExerciseId: '3_4_Sit-Up',
        targetValue: 100.0,
        currentValue: 100.0,
        unit: 'reps',
      ),
    ];
  }

  @override
  Future<List<HabitGoal>> fetchHabitGoals() async {
    await Future.delayed(const Duration(seconds: 1));
    final now = DateTime.now();
    return [
      HabitGoal(
        id: 'h1',
        title: 'Did I work out 3 times this week?',
        dueDate: DateTime(now.year, now.month, now.day + 6, 23, 59),
        isCompleted: true,
        frequency: GoalFrequency.weekly,
        completedAt: DateTime(now.year, now.month, now.day - 1),
      ),
      HabitGoal(
        id: 'h2',
        title: 'Stretch for 10 minutes today',
        dueDate: DateTime(now.year, now.month, now.day, 23, 59),
        isCompleted: false,
        frequency: GoalFrequency.once,
        completedAt: null,
      ),
    ];
  }

  @override
  Future<void> updateHabitStatus(String id, bool isCompleted) async {
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  Future<String> addMetricGoal({
    required String libraryExerciseId,
    required String title,
    required double targetValue,
    required String unit,
    required DateTime dueDate,
    GoalFrequency frequency = GoalFrequency.weekly,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return 'mock_metric_${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  Future<String> addHabitGoal({
    required String title,
    required GoalFrequency frequency,
    required DateTime dueDate,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return 'mock_habit_${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  Future<void> deleteMetricGoal(String id) async =>
      await Future.delayed(const Duration(milliseconds: 500));

  @override
  Future<void> deleteHabitGoal(String id) async =>
      await Future.delayed(const Duration(milliseconds: 500));
}
