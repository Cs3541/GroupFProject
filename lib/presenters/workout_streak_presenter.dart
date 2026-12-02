import 'dart:async';
import '../models/workout_streak_model.dart';
import 'calendar_presenter.dart';

class WorkoutStreakPresenter {
  int currentStreak = 0;

  StreamSubscription<List<DateTime>>? _completedWorkoutDatesSubscription;

  void Function()? onStreakUpdated;


  final Stream<List<DateTime>> Function() _watchCompletedDates;
  final DateTime Function() _now;

  WorkoutStreakPresenter({
    Stream<List<DateTime>> Function()? watchCompletedDates,
    DateTime Function()? now,
  }) : _watchCompletedDates =
           watchCompletedDates ?? WorkoutStreakModel.watchCompletedWorkoutDates,
       _now = now ?? DateTime.now;


  Set<DateTime> _workoutDays = {};

  bool hasLoaded = false;


  String? error;


  static const int recentDayCount = 5;

  static const String _ash = 'assets/streak/dead_streak.png';
  static const String _fire1 = 'assets/streak/streak1.png'; // 1-5 days
  static const String _fire2 = 'assets/streak/streak2.png'; // 6-12 days
  static const String _fire3 = 'assets/streak/streak3.png'; // 13-28 days
  static const String _fire4 = 'assets/streak/streak4.png'; // 29+ days


  void startListening() {
    if (_completedWorkoutDatesSubscription != null) return;

    _completedWorkoutDatesSubscription = _watchCompletedDates().listen(
      (completedDates) {
        _workoutDays = {
          for (final date in completedDates)
            DateTime(date.year, date.month, date.day),
        };
        currentStreak = _calculateCurrentStreak(completedDates);
        hasLoaded = true;
        error = null;
        onStreakUpdated?.call();
      },
      onError: (Object e) {
        error = 'Could not load your streak.';
        onStreakUpdated?.call();
      },
    );
  }

  void refresh() {
    if (!hasLoaded) return;
    currentStreak = _calculateCurrentStreak(_workoutDays.toList());
    onStreakUpdated?.call();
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
    DateTime today = _now();
    today = DateTime(today.year, today.month, today.day);

    // One rest day is allowed: the last workout can be today, yesterday, or
    // the day before. Two full days with no workout and the streak is dead.
    if (_calendarDaysBetween(sortedDates.first, today) >
        maxDaysBetweenWorkouts) {
      return 0;
    }


    int streak = 1;
    for (int i = 1; i < sortedDates.length; i++) {
      int difference = _calendarDaysBetween(sortedDates[i], sortedDates[i - 1]);
      if (difference <= maxDaysBetweenWorkouts) {
        streak++;
      } else {
        break;
      }
    }

    return streak;
  }


  static const int maxDaysBetweenWorkouts = 2;


  static int _calendarDaysBetween(DateTime earlier, DateTime later) =>
      DateTime.utc(later.year, later.month, later.day)
          .difference(DateTime.utc(earlier.year, earlier.month, earlier.day))
          .inDays;

  void stopListening() {
    _completedWorkoutDatesSubscription?.cancel();
    _completedWorkoutDatesSubscription = null;
  }



  DateTime get _today {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }


  DateTime _daysAgo(int n) =>
      DateTime(_today.year, _today.month, _today.day - n);

  bool get workedOutToday => _workoutDays.contains(_today);


  bool get restDayUsed =>
      currentStreak > 0 &&
      !workedOutToday &&
      !_workoutDays.contains(_daysAgo(1));


  String get imagePath {
    if (currentStreak <= 0) return _ash;
    if (currentStreak <= 5) return _fire1;
    if (currentStreak <= 12) return _fire2;
    if (currentStreak <= 28) return _fire3;
    return _fire4;
  }
  
  double get imageScale => imagePath == _fire1 ? 0.5 : 1.0;


  String get headline =>
      currentStreak > 0 ? '$currentStreak day streak' : 'No streak';


  String get message {
    if (currentStreak <= 0) return 'Work out today to start a new streak.';
    if (workedOutToday) return 'You worked out today. Keep it going!';
    if (restDayUsed) {
      return 'Rest day used. Work out today to keep your streak!';
    }
    return 'Work out today, or take it as your rest day.';
  }


  List<bool> get recentDays => [
    for (var i = recentDayCount - 1; i >= 0; i--)
      _workoutDays.contains(_daysAgo(i)),
  ];

  List<String> get recentDayLetters => [
    for (var i = recentDayCount - 1; i >= 0; i--)
      CalendarPresenter.weekdayLetter(_daysAgo(i)),
  ];
}
