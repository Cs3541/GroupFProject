import 'package:fallguys_fitness_app/models/exercise_log_model.dart';
import 'package:fallguys_fitness_app/models/goal_model.dart';
import 'package:fallguys_fitness_app/models/workout_model.dart';

import '../views/goals_view.dart';

class GoalsPresenter {
  final GoalsView _view;
  final GoalsRepository _goalsRepository;
  final ExerciseLogRepository _workoutRepository;

  List<MetricGoal> _metricGoals = [];
  List<HabitGoal> _habitGoals = [];
  List<LibraryExercise> _exercises = [];

  GoalsPresenter(this._view, this._goalsRepository, this._workoutRepository);

  Future<void> loadGoals() async {
    _view.showLoading();
    try {
      final results = await Future.wait([
        _goalsRepository.fetchMetricGoals(),
        _goalsRepository.fetchHabitGoals(),
        _workoutRepository.getExerciseLibrary(),
      ]);

      _metricGoals = results[0] as List<MetricGoal>;
      _habitGoals = results[1] as List<HabitGoal>;
      _exercises = results[2] as List<LibraryExercise>;

      _view.displayMetricGoals(_metricGoals);
      _view.displayHabitGoals(_habitGoals);
      _view.displayExerciseLibrary(_exercises);
    } catch (e) {
      _view.showError("Failed to load goals. $e");
    } finally {
      _view.hideLoading();
    }
  }

  Future<void> toggleHabitGoal(String id, bool newValue) async {
    final index = _habitGoals.indexWhere((g) => g.id == id);
    if (index == -1) return;

    final targetGoal = _habitGoals[index];

    // Optimistic update using copyWith
    _habitGoals[index] = targetGoal.copyWith(
      isCompleted: newValue,
      completedAt: newValue ? DateTime.now() : null,
    );
    _view.displayHabitGoals(_habitGoals);
    _view.onGoalUpdated(id);

    try {
      await _goalsRepository.updateHabitStatus(id, newValue);
    } catch (e) {
      // Rollback on failure
      _habitGoals[index] = targetGoal;
      _view.displayHabitGoals(_habitGoals);
      _view.showError("Network error: Failed to update goal.");
    }
  }

  Future<void> addMetricGoal({
    required String libraryExerciseId,
    required String title,
    required double targetValue,
    required String unit,
    required DateTime dueDate,
    GoalFrequency frequency = GoalFrequency.weekly,
  }) async {
    _view.showLoading();
    try {
      await _goalsRepository.addMetricGoal(
        libraryExerciseId: libraryExerciseId,
        title: title,
        targetValue: targetValue,
        unit: unit,
        dueDate: dueDate,
        frequency: frequency,
      );
      _metricGoals = await _goalsRepository.fetchMetricGoals();
      _view.displayMetricGoals(_metricGoals);
    } catch (e) {
      _view.showError("Failed to save metric goal.");
    } finally {
      _view.hideLoading();
    }
  }

  Future<void> addHabitGoal({
    required String title,
    required GoalFrequency frequency,
    required DateTime dueDate,
  }) async {
    _view.showLoading();
    try {
      final newId = await _goalsRepository.addHabitGoal(
        title: title,
        frequency: frequency,
        dueDate: dueDate,
      );
      _habitGoals.add(
        HabitGoal(
          id: newId,
          title: title,
          dueDate: dueDate,
          frequency: frequency,
          isCompleted: false,
          completedAt: null,
        ),
      );
      _view.displayHabitGoals(_habitGoals);
    } catch (e) {
      _view.showError("Failed to save habit goal.");
    } finally {
      _view.hideLoading();
    }
  }

  Future<void> deleteGoal(String id, {required bool isMetric}) async {
    try {
      if (isMetric) {
        _metricGoals.removeWhere((g) => g.id == id);
        _view.displayMetricGoals(_metricGoals);
        await _goalsRepository.deleteMetricGoal(id);
      } else {
        _habitGoals.removeWhere((g) => g.id == id);
        _view.displayHabitGoals(_habitGoals);
        await _goalsRepository.deleteHabitGoal(id);
      }
    } catch (e) {
      _view.showError("Failed to delete goal. Please try again.");
      await loadGoals();
    }
  }
}
