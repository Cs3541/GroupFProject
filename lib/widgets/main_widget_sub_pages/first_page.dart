//Initial page for the main widget to open to
// we can rename to main page or something later
// Carson this is where you will do the first graoh you had in mind
// remember to rename class name both here and in main_widget.dart
//when you decide on a name for this page

import 'package:flutter/material.dart';

import '../live_calories_graph.dart';

class CaloriesGraph extends StatelessWidget {
  const CaloriesGraph({
    super.key,
    required this.selectedDay,
  });

  final DateTime selectedDay;

  @override
  Widget build(BuildContext context) {
    return LiveCaloriesGraph(selectedDay: selectedDay);
  }
}