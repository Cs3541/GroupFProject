import 'package:flutter/material.dart';

import '../models/workout_model.dart';
import '../presenters/completed_workouts_presenter.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _formatDate(DateTime date) => '${_months[date.month - 1]} ${date.day}, ${date.year}';

String _formatDuration(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (hours > 0) return '${hours}h ${minutes}m';
  if (minutes > 0) return '$minutes min';
  return '$seconds sec';
}

// Drops the trailing ".0" so 50.0 shows as 50 but 52.5 stays 52.5.
String _formatWeight(double weight) =>
    weight == weight.roundToDouble() ? weight.toInt().toString() : weight.toString();

IconData _groupIcon(String? group) {
  switch (group) {
    case 'cardio':
      return Icons.directions_run;
    case 'core':
      return Icons.self_improvement;
    default:
      return Icons.fitness_center;
  }
}

// Gallery of the user's completed routines, newest first. Opened from the routines screen.
class PastWorkoutsScreen extends StatefulWidget {
  const PastWorkoutsScreen({super.key});

  @override
  State<PastWorkoutsScreen> createState() => _PastWorkoutsScreenState();
}

class _PastWorkoutsScreenState extends State<PastWorkoutsScreen> {
  final CompletedWorkoutsPresenter presenter = CompletedWorkoutsPresenter();
  final ScrollController _scrollController = ScrollController();
  bool _initialLoad = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load(presenter.loadFirstPage);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load(Future<void> Function() loader) async {
    try {
      await loader();
      _loadFailed = false;
    } catch (e) {
      _loadFailed = true;
    }
    if (!mounted) return;
    setState(() => _initialLoad = false);
  }

  // Loads the next page once the user is close to the bottom of the grid.
  void _onScroll() {
    if (!presenter.hasMore || presenter.isLoading || _loadFailed) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      setState(() {}); // show the loading spinner at the bottom
      _load(presenter.loadNextPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Past Workouts')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_initialLoad) {
      return const Center(child: CircularProgressIndicator());
    }

    final workouts = presenter.workouts;
    if (workouts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: _loadFailed
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load past workouts.'),
                    TextButton(
                      onPressed: () => _load(presenter.loadFirstPage),
                      child: const Text('Try again'),
                    ),
                  ],
                )
              : const Text(
                  'No completed workouts yet.\nFinish a routine and it will show up here.',
                  textAlign: TextAlign.center,
                ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(presenter.loadFirstPage),
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            // Extra bottom space so the last row isn't flush with (or under) the phone's nav bar.
            padding: EdgeInsets.fromLTRB(12, 12, 12, 32 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _PastWorkoutCard(workout: workouts[index]),
                childCount: workouts.length,
              ),
            ),
          ),
          if (presenter.hasMore)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Center(
                  child: _loadFailed
                      ? TextButton(
                          onPressed: () => _load(presenter.loadNextPage),
                          child: const Text('Could not load more. Try again'),
                        )
                      : const CircularProgressIndicator(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PastWorkoutCard extends StatelessWidget {
  final CompletedWorkout workout;

  const _PastWorkoutCard({required this.workout});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PastWorkoutDetailScreen(workout: workout)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _WorkoutPhoto(workout: workout, thumbnail: true)),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workout.workoutType,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_formatDate(workout.completedAt)} · ${_formatDuration(workout.durationSeconds)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// The workout's photo, or an icon for its workout group when it has no photo.
class _WorkoutPhoto extends StatelessWidget {
  final CompletedWorkout workout;
  final bool thumbnail;

  const _WorkoutPhoto({required this.workout, this.thumbnail = false});

  @override
  Widget build(BuildContext context) {
    final bytes = workout.photoBytes;
    if (bytes == null) {
      return Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(
          _groupIcon(workout.workoutGroup),
          size: thumbnail ? 48 : 72,
          color: Colors.grey,
        ),
      );
    }
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      // Grid tiles don't need the full 800px image in memory.
      cacheWidth: thumbnail ? 400 : null,
      errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image, size: 48)),
    );
  }
}

// Full view of one completed workout: photo, summary and every logged set.
class PastWorkoutDetailScreen extends StatelessWidget {
  final CompletedWorkout workout;

  const PastWorkoutDetailScreen({super.key, required this.workout});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(workout.workoutType)),
      body: ListView(
        // Extra bottom space so the last exercise isn't flush with (or under) the phone's nav bar.
        padding: EdgeInsets.only(bottom: 48 + MediaQuery.paddingOf(context).bottom),
        children: [
          if (workout.photoBytes != null)
            AspectRatio(aspectRatio: 1, child: _WorkoutPhoto(workout: workout)),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(avatar: const Icon(Icons.calendar_today, size: 18), label: Text(_formatDate(workout.completedAt))),
                Chip(avatar: const Icon(Icons.timer, size: 18), label: Text(_formatDuration(workout.durationSeconds))),
                Chip(
                  avatar: const Icon(Icons.check_circle, size: 18),
                  label: Text('${workout.setsCompleted}/${workout.totalSets} sets'),
                ),
                if (workout.workoutGroup != null)
                  Chip(avatar: Icon(_groupIcon(workout.workoutGroup), size: 18), label: Text(workout.workoutGroup!)),
              ],
            ),
          ),
          ...workout.exercises.map((exercise) => Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(exercise.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      if (exercise.sets == 0)
                        const Text('No sets logged', style: TextStyle(color: Colors.grey)),
                      for (var i = 0; i < exercise.sets; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(_setLine(exercise, i)),
                        ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }

  String _setLine(Exercise exercise, int index) {
    final reps = index < exercise.setReps.length ? exercise.setReps[index] : null;
    final weight = index < exercise.setWeights.length ? exercise.setWeights[index] : null;
    final repsText = reps == null ? '– reps' : '$reps reps';
    final weightText = weight == null ? '' : ' × ${_formatWeight(weight)} ${workout.weightUnit}';
    return 'Set ${index + 1}: $repsText$weightText';
  }
}
