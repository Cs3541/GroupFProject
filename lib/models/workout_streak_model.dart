import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class WorkoutStreakModel {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static Stream<List<DateTime>> watchCompletedWorkoutDates() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      return Stream.value([]); 
    }

    return _firestore
        .collection('users')
        .doc(userId)
        .collection('completedWorkouts')
        .snapshots()
        .map((snapshot) {
          List<DateTime> completedDates = [];
          for (var doc in snapshot.docs) {
            final data = doc.data();
            final completedDate = data['completedAt'];
            if (completedDate is Timestamp) {
              completedDates.add(completedDate.toDate());
            }
          }
          return completedDates;
        });
  }

}