import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/workout_model.dart';

// Loads the user's completed workouts for the past workouts gallery, one page at a time.
class CompletedWorkoutsPresenter {
  static const int pageSize = 20;

  final List<CompletedWorkout> _workouts = [];
  List<CompletedWorkout> get workouts => _workouts;

  DocumentSnapshot? _lastDoc;
  bool _hasMore = true;
  bool _isLoading = false;

  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;

  Future<void> loadFirstPage() async {
    _workouts.clear();
    _lastDoc = null;
    _hasMore = true;
    await loadNextPage();
  }

  // Safe to call repeatedly (e.g. while scrolling); does nothing if a load is
  // already running or every workout has been loaded.
  Future<void> loadNextPage() async {
    if (_isLoading || !_hasMore) return;
    _isLoading = true;
    try {
      final page = await CompletedWorkout.fetchPage(startAfter: _lastDoc, limit: pageSize);
      _workouts.addAll(page.workouts);
      _lastDoc = page.lastDoc ?? _lastDoc;
      _hasMore = page.workouts.length == pageSize;
    } finally {
      _isLoading = false;
    }
  }
}
