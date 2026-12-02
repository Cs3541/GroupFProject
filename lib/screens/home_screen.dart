//dont worry this will be added
import 'package:flutter/material.dart';

import '../widgets/calendar_strip_widget.dart';
import '../presenters/calendar_presenter.dart';
import '../widgets/main_widget.dart';
import '../presenters/workout_streak_presenter.dart';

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
  }

  @override
  void dispose() {
    _workoutStreakPresenter.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard'),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16.0),
          child: Row(
            children: [
              const Icon(Icons.whatshot, color: Colors.orange),
              const SizedBox(width: 4),
              Text(
                '${_workoutStreakPresenter.currentStreak}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
              onDaySelected: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            MainWidgetList(
              selectedDayLabel: _calendarPresenter.selectedDayShortLabel,
              aspectRatio: 1.6,
            ),
            const SizedBox(height: 24),
            //Temp text box that reflects the return dateGiven from presenter
            Text(
              _calendarPresenter.selectedDayLabel,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
