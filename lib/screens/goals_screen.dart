import 'package:flutter/material.dart';

import '../models/exercise_log_model.dart';
import '../models/goal_model.dart';
import '../models/workout_model.dart';
import '../presenters/goals_presenter.dart';
import '../views/goals_view.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> implements GoalsView {
  late GoalsPresenter _presenter;

  bool _isLoading = true;
  List<MetricGoal> _metricGoals = [];
  List<HabitGoal> _dailyHabitGoals = [];
  List<HabitGoal> _weeklyHabitGoals = [];
  List<HabitGoal> _oneOffHabitGoals = [];
  List<LibraryExercise> _exerciseLibrary = [];

  @override
  void initState() {
    super.initState();
    final logRepo = FirestoreExerciseLogRepository();
    _presenter = GoalsPresenter(
      this,
      FirestoreGoalsRepository(logRepo),
      logRepo,
    );
    _presenter.loadGoals();
  }

  // --- GoalsView Contract Implementation ---

  @override
  void showLoading() {
    if (!mounted) return;
    setState(() => _isLoading = true);
  }

  @override
  void hideLoading() {
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  @override
  void displayMetricGoals(List<MetricGoal> goals) {
    if (!mounted) return;
    setState(() => _metricGoals = goals);
  }

  @override
  void displayHabitGoals(List<HabitGoal> goals) {
    if (!mounted) return;
    setState(() {
      _dailyHabitGoals = goals
          .where((g) => g.frequency == GoalFrequency.daily)
          .toList();
      _weeklyHabitGoals = goals
          .where((g) => g.frequency == GoalFrequency.weekly)
          .toList();
      _oneOffHabitGoals = goals
          .where((g) => g.frequency == GoalFrequency.once)
          .toList();
    });
  }

  @override
  void onGoalUpdated(String goalId) {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void displayExerciseLibrary(List<LibraryExercise> exercises) {
    if (!mounted) return;
    setState(() => _exerciseLibrary = exercises);
  }

  @override
  void showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.red,
      ),
    );
  }

  DateTime _defaultDueDate(GoalFrequency frequency) {
    final now = DateTime.now();
    switch (frequency) {
      case GoalFrequency.daily:
        return DateTime(now.year, now.month, now.day, 23, 59);
      case GoalFrequency.weekly:
      case GoalFrequency.once:
        final weekOut = now.add(const Duration(days: 6));
        return DateTime(weekOut.year, weekOut.month, weekOut.day, 23, 59);
    }
  }

  String _formatDate(DateTime date) => '${date.month}/${date.day}/${date.year}';

  void _showAddGoalDialog() {
    final titleController = TextEditingController();
    final targetController = TextEditingController();
    final unitController = TextEditingController();
    bool isMetric = true;
    LibraryExercise? selectedExercise;
    GoalFrequency selectedFrequency = GoalFrequency.daily;
    DateTime selectedDueDate = _defaultDueDate(selectedFrequency);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Set New Goal'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Metric')),
                        ButtonSegment(value: false, label: Text('Habit')),
                      ],
                      selected: {isMetric},
                      onSelectionChanged: (Set<bool> newSelection) {
                        setDialogState(() {
                          isMetric = newSelection.first;
                          selectedFrequency = isMetric
                              ? GoalFrequency.weekly
                              : GoalFrequency.daily;
                          selectedDueDate = _defaultDueDate(selectedFrequency);
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    if (isMetric) ...[
                      Autocomplete<LibraryExercise>(
                        displayStringForOption: (option) => option.name,
                        optionsBuilder: (TextEditingValue textEditingValue) {
                          if (textEditingValue.text.trim().isEmpty) {
                            return const Iterable<LibraryExercise>.empty();
                          }
                          return _exerciseLibrary.where(
                            (ex) => ex.matches(textEditingValue.text),
                          );
                        },
                        onSelected: (LibraryExercise selection) {
                          selectedExercise = selection;
                        },
                        fieldViewBuilder:
                            (
                              context,
                              controller,
                              focusNode,
                              onEditingComplete,
                            ) {
                              return TextField(
                                controller: controller,
                                focusNode: focusNode,
                                onChanged: (_) => selectedExercise = null,
                                decoration: const InputDecoration(
                                  labelText: 'Search Exercise',
                                ),
                              );
                            },
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: targetController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Target Value',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: unitController,
                        decoration: const InputDecoration(
                          labelText: 'Unit (e.g. lbs, reps, miles)',
                        ),
                      ),
                    ] else ...[
                      TextField(
                        controller: titleController,
                        decoration: const InputDecoration(
                          labelText: 'Habit Title (e.g. Stretch 10 mins)',
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SegmentedButton<GoalFrequency>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        selectedBackgroundColor: Theme.of(context)
                            .colorScheme
                            .primary,
                        selectedForegroundColor: Theme.of(context)
                            .colorScheme
                            .onPrimary,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      segments: const [
                        ButtonSegment(
                          value: GoalFrequency.once,
                          label: Text('Once', maxLines: 1, softWrap: false),
                        ),
                        ButtonSegment(
                          value: GoalFrequency.daily,
                          label: Text('Daily', maxLines: 1, softWrap: false),
                        ),
                        ButtonSegment(
                          value: GoalFrequency.weekly,
                          label: Text('Weekly', maxLines: 1, softWrap: false),
                        ),
                      ],
                      selected: {selectedFrequency},
                      onSelectionChanged: (Set<GoalFrequency> newSelection) {
                        setDialogState(() {
                          selectedFrequency = newSelection.first;
                          selectedDueDate = _defaultDueDate(selectedFrequency);
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text('Due: ${_formatDate(selectedDueDate)}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDueDate,
                          firstDate: DateTime.now().subtract(
                            const Duration(days: 1),
                          ),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365 * 2),
                          ),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            selectedDueDate = DateTime(
                              picked.year,
                              picked.month,
                              picked.day,
                              23,
                              59,
                            );
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (isMetric) {
                      if (selectedExercise == null) return;
                      final target =
                          double.tryParse(targetController.text.trim()) ?? 0.0;
                      if (target <= 0) return;
                      final unit = unitController.text.trim();
                      if (unit.isEmpty) return;

                      _presenter.addMetricGoal(
                        libraryExerciseId: selectedExercise!.id,
                        title: selectedExercise!.name,
                        targetValue: target,
                        unit: unit,
                        dueDate: selectedDueDate,
                        frequency: selectedFrequency,
                      );
                    } else {
                      final title = titleController.text.trim();
                      if (title.isEmpty) return;
                      _presenter.addHabitGoal(
                        title: title,
                        frequency: selectedFrequency,
                        dueDate: selectedDueDate,
                      );
                    }
                    Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool?> _confirmDeleteGoal() {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Goal'),
          content: const Text('Are you sure you want to delete this goal?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text(
                'Delete',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHabitSection(String heading, List<HabitGoal> goals) {
    if (goals.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Text(
            heading,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Card(
          elevation: 2,
          child: Column(
            children: goals
                .map(
                  (goal) => Dismissible(
                    key: Key('habit_${goal.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: Colors.red,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20.0),
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    confirmDismiss: (_) => _confirmDeleteGoal(),
                    onDismissed: (_) =>
                        _presenter.deleteGoal(goal.id, isMetric: false),
                    child: CheckboxListTile(
                      title: Text(
                        goal.title,
                        style: TextStyle(
                          decoration: goal.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: goal.isCompleted
                              ? Colors.grey
                              : Colors.black87,
                        ),
                      ),
                      subtitle: Text('Due ${_formatDate(goal.dueDate)}'),
                      value: goal.isCompleted,
                      onChanged: (bool? value) {
                        if (value != null) {
                          _presenter.toggleHabitGoal(goal.id, value);
                        }
                      },
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  // --- UI Build Method ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Goals'), centerTitle: true),
      floatingActionButton: FloatingActionButton(
        heroTag: 'goals_screen_fab',
        onPressed: _showAddGoalDialog,
        child: const Icon(Icons.add),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _presenter.loadGoals(),
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8.0),
                    child: Text(
                      'Metric Tracking',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_metricGoals.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(
                        'No metric goals yet. Tap + to create one.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ..._metricGoals.map((goal) {
                    final progress = goal.targetValue > 0
                        ? (goal.currentValue / goal.targetValue).clamp(0.0, 1.0)
                        : 0.0;
                    return Dismissible(
                      key: Key('metric_${goal.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20.0),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      confirmDismiss: (_) => _confirmDeleteGoal(),
                      onDismissed: (_) =>
                          _presenter.deleteGoal(goal.id, isMetric: true),
                      child: Card(
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 12.0),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      goal.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${goal.currentValue} / ${goal.targetValue} ${goal.unit}',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${goal.frequency.name.toUpperCase()} • Due ${_formatDate(goal.dueDate)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(value: progress),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  _buildHabitSection('Daily Goals', _dailyHabitGoals),
                  _buildHabitSection('Weekly Goals', _weeklyHabitGoals),
                  _buildHabitSection('One-Time Goals', _oneOffHabitGoals),
                ],
              ),
            ),
    );
  }
}
