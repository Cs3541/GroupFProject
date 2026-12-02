import 'package:cloud_firestore/cloud_firestore.dart';
import 'package: firebase_auth/firebase_auth.dart';

import 'exercise_log_model.dart';
import 'workout_model.dart';

enum WorkoutEntrySource{
  routine, exercise;
  //finied routine from the completed workouts
  //and single exercise from the logs
  static WorkoutEntrySource fromString(String? value) => value == 'exercise'
      ? WorkoutEntrySource.exercise
      : WorkoutEntrySource.routine; 
}
//date helper class to look up stored values by date
class DateKey{
  DateKey._();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String of(DateTime d){
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static DateTime parse(String key){
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }
}