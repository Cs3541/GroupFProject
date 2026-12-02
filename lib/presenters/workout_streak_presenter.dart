import 'dart:async';
import '../models/workout_streak_model.dart';

class WorkoutStreakPresenter {
  int currentStreak = 0;

  StreamSubscription<List<DateTime>>? _completedWorkoutDatesSubscription;

  void Function()? onStreakUpdated;

  void startListening() {
    if(_completedWorkoutDatesSubscription != null) return; 

    _completedWorkoutDatesSubscription = WorkoutStreakModel.watchCompletedWorkoutDates().listen((completedDates) {
      currentStreak = _calculateCurrentStreak(completedDates);
      onStreakUpdated?.call();
    });
    
    
  }

  int _calculateCurrentStreak(List<DateTime> completedDates) {
    if (completedDates.isEmpty) return 0;

    Set<DateTime> workoutDates = {};

    for (var date in completedDates) {
      DateTime day = DateTime(date.year, date.month, date.day);
      if (!workoutDates.contains(day)) {
        workoutDates.add(day);
      }
    }

    List<DateTime> sortedDates = workoutDates.toList()
      ..sort((a, b) => b.compareTo(a));
    DateTime today = DateTime.now();
    today = DateTime(today.year, today.month, today.day);
    DateTime yesterday = today.subtract(const Duration(days: 1));

    if (sortedDates.first.isBefore(yesterday)) {
      return 0;
    }

    int streak = 1;
    for (int i = 1; i < sortedDates.length; i++) {
      int difference = sortedDates[i - 1].difference(sortedDates[i]).inDays;
      if (difference == 1) {
        streak++;
      } else {
        break;
      }
    }

    return streak;
  }

  void stopListening() {
    _completedWorkoutDatesSubscription?.cancel();
    _completedWorkoutDatesSubscription = null;
  }

}