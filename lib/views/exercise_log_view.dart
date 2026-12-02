import '../models/exercise_log_model.dart';
import '../models/goal_model.dart';
import '../models/workout_model.dart';

abstract class ExerciseLogView {
  void showLoading();
  void hideLoading();
  void displayExerciseLibrary(List<LibraryExercise> exercises);
  void displayRecentLogs(List<ExerciseLog> logs);
  void displayGoalSuggestions(List<MetricGoal> goals);
  void displayRoutines(List<Workout> routines);
  void onLogSaved();
  void showError(String message);
}
