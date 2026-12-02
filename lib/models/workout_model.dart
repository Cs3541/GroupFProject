import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'calorie_calculator_model.dart';

// this is some new items that have been added to show individual excersizes within the workout.
class Exercise {
  String name;
  String? libraryExerciseId;
  int sets;
  List<bool> completedSets;
  List<int?> setReps;
  List<double?> setWeights;
  int? weight;
  // How long this exercise should take, in seconds. Null means no timer.
  bool isCompleted;
  int? durationSeconds;

  Exercise({
    required this.name,
    this.libraryExerciseId,
    this.sets = 3,
    List<bool>? completedSets,
    List<int?>? setReps,
    List<double?>? setWeights,
    this.weight,
    this.isCompleted = false,
    this.durationSeconds,
  }): completedSets = completedSets ?? List.filled(sets, false),
      setReps = (setReps != null && setReps.length == sets) ? setReps : List<int?>.filled(sets, null),
      setWeights = (setWeights != null && setWeights.length == sets) ? setWeights : List<double?>.filled(sets, null);

  // Builds an Exercise from text like "Pushups:60" (60 second timer) or "Plank" (no timer).
  factory Exercise.fromInput(String input) {
    final entry = input.trim();
    final colon = entry.lastIndexOf(':');
    if (colon != -1) {
      final name = entry.substring(0, colon).trim();
      final seconds = int.tryParse(entry.substring(colon + 1).trim());
      if (name.isNotEmpty && seconds != null && seconds > 0) {
        return Exercise(name: name, durationSeconds: seconds);
      }
    }
    return Exercise(name: entry);
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'libraryExerciseId': libraryExerciseId,
      'sets': sets,
      'completedSets': completedSets,
      'setReps': setReps,
      'setWeights': setWeights,
      'weight': weight,
      'isCompleted': isCompleted,
      'durationSeconds': durationSeconds,
    };
  }
  //Changes number of sets (optionally) and clears everything logged for them
  void resetSets([int? newSets]) {
    sets = newSets ?? sets;
    completedSets = List.filled(sets, false);
    setReps = List<int?>.filled(sets, null);
    setWeights = List<double?>.filled(sets, null);
    isCompleted = false;
  }
}
// end


class Workout {
  String? id;
  String workoutType;
  int duration;
  int? reps;
  int? weight;
  bool isCompleted;
  // new section
  String? workoutGroup;
  List<Exercise> exercises;
  int likes;

  Workout({
    this.id,
    required this.workoutType,
    required this.duration,
    this.reps,
    this.weight,
    this.isCompleted = false,
    this.workoutGroup,
    this.exercises = const [],
    this.likes = 0,
  });

  static final _firestore = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;

  // Helper to get the correct collection path
  static CollectionReference _userWorkoutsRef(String userId) {
    return _firestore.collection('users').doc(userId).collection('workouts');
  }

  static Future<List<Workout>> fetchWorkout() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return [];

    final snapshot = await _userWorkoutsRef(userId).get();

    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;

      // new stuff
      final exercisesData = data['exercises'] as List?;
      final exercises = exercisesData?.map((exerciseData){
        final exerciseMap = Map<String, dynamic>.from(exerciseData as Map);

        return Exercise(
          name: exerciseMap['name'] ?? '',
          libraryExerciseId: exerciseMap['libraryExerciseId'],
          sets: exerciseMap['sets'] ?? 3,
          completedSets: exerciseMap['completedSets'] == null
              ? null
              : List<bool>.from(exerciseMap['completedSets'] ?? false),
          //Adding the ability to save reps and weights
          setReps: (exerciseMap['setReps'] as List?)?.map((r) => (r as num?)?.toInt()).toList(),
          setWeights: (exerciseMap['setWeights'] as List?)?.map((w) => (w as num?)?.toDouble()).toList(),
          weight: exerciseMap['weight'],
          isCompleted: exerciseMap['isCompleted'] ?? false,
          // older saved exercises won't have this field, so it stays null
          durationSeconds: (exerciseMap['durationSeconds'] as num?)?.toInt(),
        );
      }).toList();

      //end new
      return Workout(
        id: doc.id,
        workoutType: data['workoutType'] ?? '',
        duration: data['duration'] ?? 0,
        reps: data['reps'],
        weight: data['weight'],
        isCompleted: data['isCompleted'] ?? false,

        // new section
        workoutGroup: data['workoutGroup'],
        exercises: exercises ?? [],
        likes: data['likes'] ?? 0,
        // end new section
      );
    }).toList();
  }
// edited to add workout groups and exercise names.
  static Future<String?> addWorkout(String workoutType, int duration, {String? workoutGroup, List<Exercise> exercises = const [],}) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return null;

    final newDocRef = await _userWorkoutsRef(userId).add({
      'workoutType': workoutType,
      'duration': duration,
      'reps': 0,
      'weight': 0,
      'isCompleted': false,
      'workoutGroup': workoutGroup,
      'exercises' : exercises.map((exercise) => exercise.toMap()).toList(),
      'likes': 0,
    });

    return newDocRef.id;
  }




  // Refactored to accept just the ID and the new status to decouple from UI state
  static Future<void> updateCompletionStatus(
    String workoutId,
    bool isCurrentlyCompleted,
  ) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    final docRef = _userWorkoutsRef(userId).doc(workoutId);

    await docRef.update({'isCompleted': !isCurrentlyCompleted});
  }

  //new thing to save the completion status of individual exercises within a workout
  static Future<void> updateExerciseStatus(
    String workoutId,
    List<Exercise> exercises,
  ) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    final exerciseData = exercises.map((exercise) => exercise.toMap()).toList();
    await _userWorkoutsRef(userId).doc(workoutId).update({'exercises': exerciseData});
  }

  //new likes section
  static Future<void> updateLikes(String workoutId, int likes) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    await _userWorkoutsRef(userId).doc(workoutId).update({'likes': likes});
  }
//reads in the user's preferred units from their profile
static Future<String> fetchWeightUnit() async {
  final userId = _auth.currentUser?.uid;
  if (userId == null) return 'kg';

  final snapshot = await _firestore.collection('users').doc(userId).get();
  return snapshot.data()?['preferredUnits'] == 'imperial' ? 'lbs' : 'kg';
}
//Saves a completed routine to the firestore database.
static Future<String?> saveCompletedWorkout(Workout workout, DateTime startedAt, String weightUnit) async {
  final userId = _auth.currentUser?.uid;
  if (userId == null) return null;

  final completedAt = DateTime.now();
  final totalSets = workout.exercises.fold<int>(0, (total, e) => total + e.sets);
  final setsCompleted = workout.exercises.fold<int>(0, (total, e) => total + e.completedSets.where((done) => done).length);
  //Changing the way the name of the workout is saved to the completed workouts collection.
  final safeName = workout.workoutType.trim().replaceAll('/', '-');
  final docId = '${workout.id ?? safeName}_${startedAt.microsecondsSinceEpoch}';

  final exerciseData = workout.exercises.map((exercise) {
    return <String, dynamic>{
      ...exercise.toMap(),
      'completedSets': List<bool>.from(exercise.completedSets),
      'setReps': List<int?>.from(exercise.setReps),
      'setWeights': List<double?>.from(exercise.setWeights),
    };
  }).toList();

  final record = <String, dynamic>{
    'routineId': workout.id,
    'workoutType': workout.workoutType,
    'workoutGroup': workout.workoutGroup,
    'startedAt': Timestamp.fromDate(startedAt),
    'completedAt': Timestamp.fromDate(completedAt),
    'durationSeconds': completedAt.difference(startedAt).inSeconds,
    'totalSets': totalSets,
    'setsCompleted': setsCompleted,
    'weightUnit': weightUnit,
    'exercises': exerciseData,
  };

  final userRef = _firestore.collection('users').doc(userId);
  final completedRef = userRef.collection('completedWorkouts').doc(docId);

  try {
    await _firestore.runTransaction<void>((transaction) async {
      final existing = await transaction.get(completedRef);
      if (existing.exists) return;

      final profile = await transaction.get(userRef);
      final storedWeight = profile.data()?['weightKg'];
      final profileIds = <String?>[];
      final resolvedProfiles = <String, String?>{};

      for (final exercise in exerciseData) {
        final completed = exercise['completedSets'] as List<bool>;
        if (!completed.any((done) => done)) continue;

        final id = exercise['libraryExerciseId'] as String?;

        if (id == null || id.isEmpty) {
          profileIds.add(null);
          continue;
        }

        if (!resolvedProfiles.containsKey(id)) {
          final libraryRef = _firestore.collection('exercises').doc(id);
          final libraryEntry = await transaction.get(libraryRef);
          final category = libraryEntry.data()?['category'];

          resolvedProfiles[id] = CalorieCalculator.profileIdFor(
            exerciseId: id,
            category: category is String ? category : null,
          );
        }

        profileIds.add(resolvedProfiles[id]);
      }

      final estimate = CalorieCalculator.estimateRoutine(
        bodyWeightKg:
            storedWeight is num ? storedWeight.toDouble() : null,
        durationSeconds: completedAt.difference(startedAt).inSeconds,
        profileIds: profileIds,
      );

      transaction.set(completedRef, {
        ...record,
        ...estimate,
      });
    });
  } on FirebaseException {
    return null;
  }

  return docId;
}

// end
  static Future<void> deleteWorkout(String id) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    await _userWorkoutsRef(userId).doc(id).delete();
  }
}




// ---------------- exercise library ----------------
// An exercise from the shared 'exercises' collection (the library),
// not to be confused with Exercise above, which is one entry inside a routine.
class LibraryExercise {
  final String id;
  final String name;
  final String nameLower;
  final List<String> searchTokens;
  final List<String> images;
  final List<String> instructions;
  final List<String> primaryMuscles;
  final String? equipment;
  final String? level;
  final String? category;

  LibraryExercise({
    required this.id,
    required this.name,
    required this.nameLower,
    this.searchTokens = const [],
    this.images = const [],
    this.instructions = const [],
    this.primaryMuscles = const [],
    this.equipment,
    this.level,
    this.category,
  });

  static final _firestore = FirebaseFirestore.instance;

  // Some library documents have missing fields or empty arrays, so every field has a safe default.
  factory LibraryExercise.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    final name = (data['name'] as String?) ?? doc.id.replaceAll('_', ' ');

    return LibraryExercise(
      id: doc.id,
      name: name,
      nameLower: (data['nameLower'] as String?) ?? name.toLowerCase(),
      searchTokens: _stringList(data['searchTokens']),
      images: _stringList(data['images']),
      instructions: _stringList(data['instructions']),
      primaryMuscles: _stringList(data['primaryMuscles']),
      equipment: data['equipment'] as String?,
      level: data['level'] as String?,
      category: data['category'] as String?,
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return [];
    return value.map((item) => item.toString()).toList();
  }

  // Reads the whole library collection, sorted alphabetically by name.
  static Future<List<LibraryExercise>> fetchLibrary() async {
    final snapshot = await _firestore.collection('exercises').get();
    final library = snapshot.docs.map(LibraryExercise.fromFirestore).toList();
    library.sort((a, b) => a.nameLower.compareTo(b.nameLower));
    return library;
  }

  // Splits text the same way the search tokens were made: lowercase, broken on anything
  // that isn't a letter or digit. "3/4 Sit-Up" -> [3, 4, sit, up]
  static List<String> _words(String text) {
    return text
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((word) => word.isNotEmpty)
        .toList();
  }

  // True when every typed word matches a search token, or (because the tokens aren't
  // exhaustive) is the start of a word in the name. An empty query matches everything.
  bool matches(String query) {
    final typedWords = _words(query);
    if (typedWords.isEmpty) return true;

    final nameWords = _words(nameLower);
    return typedWords.every((typed) =>
        searchTokens.contains(typed) ||
        nameWords.any((word) => word.startsWith(typed)));
  }
}
// end exercise library