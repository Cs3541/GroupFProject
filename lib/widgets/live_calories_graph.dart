import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../widgets/progress_graph.dart';

class LiveCaloriesGraph extends StatefulWidget {
  const LiveCaloriesGraph({
    super.key,
    required this.selectedDay,
  });

  final DateTime selectedDay;

  @override
  State<LiveCaloriesGraph> createState() => _LiveCaloriesGraphState();
}

class _LiveCaloriesGraphState extends State<LiveCaloriesGraph> {
  static const _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  bool _showStepCalories = false;
  String? _uid;
  late DateTime _day;
  late DateTime _weekStart;

  Stream<QuerySnapshot<Map<String, dynamic>>>? _workoutsStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _logsStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _stepsStream;

  int _weekVersion = 0;
  int _stepsVersion = 0;

  @override
  void initState() {
    super.initState();
    _connect(force: true);
  }

  @override
  void didUpdateWidget(covariant LiveCaloriesGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    _connect();
  }

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  void _connect({bool force = false}) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    final day = DateTime(
      widget.selectedDay.year,
      widget.selectedDay.month,
      widget.selectedDay.day,
    );

    final weekStart = DateTime(
      day.year,
      day.month,
      day.day - day.weekday + 1,
    );

    final weekChanged = force || uid != _uid || weekStart != _weekStart;

    _uid = uid;
    _day = day;
    _weekStart = weekStart;

    if (uid == null) {
      _workoutsStream = null;
      _logsStream = null;
      _stepsStream = null;
      return;
    }

    final user = FirebaseFirestore.instance.collection('users').doc(uid);

    if (weekChanged) {
      final end = DateTime(
        weekStart.year,
        weekStart.month,
        weekStart.day + 7,
      );

      _workoutsStream = user
          .collection('completedWorkouts')
          .where(
            'completedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(weekStart),
          )
          .where(
            'completedAt',
            isLessThan: Timestamp.fromDate(end),
          )
          .snapshots(includeMetadataChanges: true);

      _logsStream = user
          .collection('exercise_logs')
          .where(
            'loggedAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(weekStart),
          )
          .where(
            'loggedAt',
            isLessThan: Timestamp.fromDate(end),
          )
          .snapshots(includeMetadataChanges: true);

      _stepsStream = user
          .collection('exercise_logs')
          .where(
            'dateKey',
            isGreaterThanOrEqualTo: _dateKey(weekStart),
          )
          .where(
            'dateKey',
            isLessThan: _dateKey(end),
          )
          .snapshots(includeMetadataChanges: true);

      _weekVersion++;
      _stepsVersion++;
    }
  }

  Widget _read<T>({
    required Stream<T>? stream,
    required String streamKey,
    required String errorMessage,
    required Widget Function(T value) builder,
  }) {
    return StreamBuilder<T>(
      key: ValueKey(streamKey),
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(errorMessage, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () {
                      setState(() => _connect(force: true));
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        return builder(snapshot.data as T);
      },
    );
  }

  Widget _buildGraph(
    QuerySnapshot<Map<String, dynamic>>? workouts,
    QuerySnapshot<Map<String, dynamic>>? logs,
    QuerySnapshot<Map<String, dynamic>> stepsDocuments,
  ) {
    final values = List<double>.filled(7, 0);
    final missingDays = List<bool>.filled(7, false);

    final end = DateTime(
      _weekStart.year,
      _weekStart.month,
      _weekStart.day + 7,
    );

    var activityCount = 0;
    var estimatedCount = 0;
    var missingCount = 0;

    void addActivity(
      Map<String, dynamic> data,
      String dateField, {
      DateTime? calendarDay,
    }) {
      final timestamp = data[dateField];
      if (calendarDay == null && timestamp is! Timestamp) return;

      final date =
          calendarDay ?? (timestamp as Timestamp).toDate().toLocal();

      if (date.isBefore(_weekStart) || !date.isBefore(end)) return;

      final index = date.weekday - 1;
      final calories = data['estimatedActiveKcal'];

      activityCount++;

      if (data['calorieEstimateStatus'] != 'estimated' ||
          calories is! num ||
          !calories.toDouble().isFinite ||
          calories < 0) {
        missingCount++;
        missingDays[index] = true;
        return;
      }

      estimatedCount++;
      values[index] += calories.toDouble();
    }

    if (!_showStepCalories) {
      for (final document in workouts?.docs ?? []) {
        addActivity(document.data(), 'completedAt');
      }

      for (final document in logs?.docs ?? []) {
        final data = document.data();

        if (data['entryType'] == 'daily_steps') continue;

        final completedWorkoutId = data['completedWorkoutId'];

        if (completedWorkoutId is String &&
            completedWorkoutId.trim().isNotEmpty) {
          continue;
        }

        addActivity(data, 'loggedAt');
      }
    }

    Map<String, dynamic>? selectedSteps;
    var weeklySteps = 0;

    for (final document in stepsDocuments.docs) {
      final data = document.data();
      final key = data['dateKey'];

      if (data['entryType'] != 'daily_steps' ||
          key is! String ||
          document.id != 'daily_steps_$key') {
        continue;
      }

      final day = DateTime.tryParse(key);

      if (day == null ||
          _dateKey(day) != key ||
          day.isBefore(_weekStart) ||
          !day.isBefore(end)) {
        continue;
      }

      if (key == _dateKey(_day)) {
        selectedSteps = data;
      }

      final steps = data['steps'];

      if (steps is num &&
          steps.toDouble().isFinite &&
          steps >= 0 &&
          steps % 1 == 0) {
        weeklySteps += steps.toInt();
      }

      if (_showStepCalories) {
        addActivity(data, 'loggedAt', calendarDay: day);
      }
    }

    final rawSteps = selectedSteps?['steps'];

    final String stepsText;

    if (selectedSteps == null) {
      stepsText = 'Steps not logged';
    } else if (rawSteps is num &&
        rawSteps.toDouble().isFinite &&
        rawSteps >= 0 &&
        rawSteps % 1 == 0) {
      stepsText = '${rawSteps.toInt()} steps';
    } else {
      stepsText = 'Steps unavailable';
    }

    final total = values.fold<double>(
      0,
      (sum, value) => sum + value,
    );

    final peak = values.fold<double>(
      0,
      (highest, value) => value > highest ? value : highest,
    );

    final interval = peak == 0 ? 25.0 : (peak / 4).ceilToDouble();

    final labels = List<String>.generate(
      7,
      (index) => '${_weekdays[index]}${missingDays[index] ? '*' : ''}',
    );

    final sunday = DateTime(
      _weekStart.year,
      _weekStart.month,
      _weekStart.day + 6,
    );

    final range =
        '${_weekStart.month}/${_weekStart.day}/${_weekStart.year}'
        ' – ${sunday.month}/${sunday.day}/${sunday.year}';

    final selectedDate = '${_day.month}/${_day.day}/${_day.year}';

    final cached = (workouts?.metadata.isFromCache ?? false) ||
        (logs?.metadata.isFromCache ?? false) ||
        stepsDocuments.metadata.isFromCache;

    final subtitle = [
      range,
      '$selectedDate: $stepsText',
      if (_showStepCalories) '$weeklySteps steps recorded this week.',
      if (_showStepCalories)
        'Rough estimate from height and weight; assumes ordinary level walking.',
      if (_showStepCalories)
        'May overlap with logged workouts; totals are separate.',
      if (missingCount > 0)
        _showStepCalories
            ? '$missingCount ${missingCount == 1 ? 'day has' : 'days have'} no walking calorie estimate.'
            : '$missingCount ${missingCount == 1 ? 'activity has' : 'activities have'} no calorie estimate.',
      if (missingCount > 0 && estimatedCount > 0)
        '* Incomplete calorie estimates',
      if (cached) 'Showing cached data.',
    ].join('\n');

    final String summary;
    final String? emptyMessage;

    if (activityCount == 0) {
      summary = '0 recorded kcal';
      emptyMessage = _showStepCalories
          ? 'No steps logged for this week.'
          : 'No workouts logged for this week.';
    } else if (estimatedCount == 0) {
      summary = 'Unavailable';
      emptyMessage = _showStepCalories
          ? 'Save your daily steps again with height and weight in Profile.'
          : 'These activities do not have calorie estimates.';
    } else {
      summary = '${total.toStringAsFixed(0)} kcal';
      emptyMessage = null;
    }

    return ProgressGraph(
      title: _showStepCalories
          ? 'Estimated walking calories'
          : 'Workout calories',
      summary: summary,
      subtitle: subtitle,
      values: values,
      labels: labels,
      color: Colors.deepOrange,
      minY: 0,
      maxY: interval * 5,
      yInterval: interval,
      isBarChart: true,
      badgeLabel: missingCount == 0
          ? 'Estimated'
          : estimatedCount == 0
              ? 'No estimates'
              : 'Partial estimate',
      emptyMessage: emptyMessage,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_uid == null) {
      return const Center(
        child: Text('Sign in to view your activity.'),
      );
    }

    final graph = _read<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stepsStream,
      streamKey: 'steps-$_stepsVersion',
      errorMessage: 'Unable to load daily steps.',
      builder: (steps) {
        if (_showStepCalories) {
          return _buildGraph(null, null, steps);
        }

        return _read<QuerySnapshot<Map<String, dynamic>>>(
          stream: _workoutsStream,
          streamKey: 'workouts-$_weekVersion',
          errorMessage: 'Unable to load completed workouts.',
          builder: (workouts) {
            return _read<QuerySnapshot<Map<String, dynamic>>>(
              stream: _logsStream,
              streamKey: 'logs-$_weekVersion',
              errorMessage: 'Unable to load exercise logs.',
              builder: (logs) => _buildGraph(workouts, logs, steps),
            );
          },
        );
      },
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Workouts'),
                selected: !_showStepCalories,
                onSelected: (_) {
                  setState(() => _showStepCalories = false);
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Steps'),
                selected: _showStepCalories,
                onSelected: (_) {
                  setState(() => _showStepCalories = true);
                },
              ),
            ],
          ),
        ),
        Expanded(child: graph),
      ],
    );
  }
}