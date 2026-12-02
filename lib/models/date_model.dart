import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';


enum WorkoutEntrySource{
  routine, exercise;
  //finished routine from the completed workouts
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

class WorkoutDates {
  final Set<String> _keys;

  WorkoutDates(Iterable<DateTime> times)
      : _keys = times.map(DateKey.of).toSet();

    const WorkoutDates.empty() : _keys = const {};

    bool hasWorkoutOn(DateTime day) => _keys.contains(DateKey.of(day));
    //returns true if no day in the range has a workout logged
    bool get isEmpty => _keys.isEmpty;
    //how many days within a range have a workout recorded/logged
    int get dayCount => _keys.length;
}

abstract class WorkoutDatesRepository{
  Future<WorkoutDates> getWorkoutDates(DateTime start, DateTime end);
}

class FirestoreWorkoutDatesRepository implements WorkoutDatesRepository{
  //bool to include single exercises that are logged rather than JUST routines
  final bool includeExerciseLogs;
  FirestoreWorkoutDatesRepository({this.includeExerciseLogs = true});

  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  @override
  Future<WorkoutDates> getWorkoutDates(DateTime start, DateTime end) async {
    final userId = _auth.currentUser?.uid;
    if(userId == null) return const WorkoutDates.empty();

    final user = _firestore.collection('users').doc(userId);
    final from = DateKey.dateOnly(start);
    final until = DateTime(end.year, end.month, end.day + 1 );

//returns completed workouts and exercise logs that are on or after the start date
// AND will return null if there is no user signed in 
    final queries = [
      _timesIn(
        user.collection('completedWorkouts'),
        'comletedAt',
        from,
        until,
      ),
      if(includeExerciseLogs)
        _timesIn(
          user.collection('exercise_logs'),
          'loggedAt',
          from,
          until,
        ),
    ];
    final results = await Future.wait(queries);
    return WorkoutDates(results.expand((times) => times));

  }
  //returns the timestamp of each document within the collection 
  //that is either on or after and before
Future<List<DateTime>> _timesIn(
    CollectionReference<Map<String, dynamic>> collection,
    String field,
    DateTime from,
    DateTime until,
  ) async {
    final snapshot = await collection
        .where(field, isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .where(field, isLessThan: Timestamp.fromDate(until))
        .get();
    return [
      for (final doc in snapshot.docs)
        if (doc.data()[field] case final Timestamp ts) ts.toDate(),
    ];
  }
}