//dont worry this will be added
import 'package:flutter/material.dart';

import '../widgets/calendar_strip_widget.dart';
import '../presenters/calendar_presenter.dart';
import '../widgets/main_widget.dart';
import '../presenters/workout_streak_presenter.dart';
import '../models/date_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final CalendarPresenter _calendarPresenter = CalendarPresenter();
  final WorkoutStreakPresenter _workoutStreakPresenter = WorkoutStreakPresenter();

  @override
  void initState() {
    super.initState();
    _workoutStreakPresenter.onStreakUpdated = () {
      if (!mounted) return;
      setState(() {});
    };
    _workoutStreakPresenter.startListening();
    _loadWorkoutDates();
  }

  @override
  void dispose() {
    _workoutStreakPresenter.stopListening();
    super.dispose();
  }

  final WorkoutDatesRepository _datesRepo = FirestoreWorkoutDatesRepository();

  WorkoutDates _workoutDates = const WorkoutDates.empty();

  //loads the immidiate week on strip
  //plus the week ahead as well as the week behind
  Future<void> _loadWorkoutDates() async {
    final page = _calendarPresenter.pageOffset;
    final start = _calendarPresenter.daysForPage(page - 1).first;
    final end = _calendarPresenter.daysForPage(page + 1).last;
    try {
      final dates = await _datesRepo.getWorkoutDates(start, end);
      if (mounted) setState(() => _workoutDates = dates);
    } catch (e) {
      debugPrint('Failed to load workout dates: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Row(
              children: [
                const Icon(Icons.whatshot, color: Colors.orange),
                const SizedBox(width: 4),
                Text(
                  '${_workoutStreakPresenter.currentStreak}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            CalendarStrip(
              presenter: _calendarPresenter,
              isMarked: _workoutDates.hasWorkoutOn,
              onDaySelected: (_) {
                setState(() {});
                _loadWorkoutDates();
              },
            ),
            const SizedBox(height: 16),
            MainWidgetList(
              selectedDayLabel: _calendarPresenter.selectedDayShortLabel,
              selectedDay: _calendarPresenter.selectedDay,
              aspectRatio: 1.6,
            ),
            const SizedBox(height: 24),
            //Temp text box that reflects the return dateGiven from presenter
          ],
        ),
      ),
    );
  }
}