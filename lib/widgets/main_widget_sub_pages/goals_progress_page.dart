// Streak tab of the main widget: a fire that grows with the streak, the streak
// length and a message underneath, and a row of the last 5 days (today on the
// far right) checked green if worked out. The streak itself comes from
// WorkoutStreakPresenter / WorkoutStreakModel.

import 'package:flutter/material.dart';

import '../../presenters/workout_streak_presenter.dart';

class StreakPage extends StatefulWidget {
  /// Optional so tests can pass one with fake data; the app makes its own,
  /// which reads Firestore.
  final WorkoutStreakPresenter? presenter;

  const StreakPage({super.key, this.presenter});

  @override
  State<StreakPage> createState() => _StreakPageState();
}

class _StreakPageState extends State<StreakPage> with WidgetsBindingObserver {
  static const double _fireHeight = 120;

  late final WorkoutStreakPresenter _presenter;

  @override
  void initState() {
    super.initState();
    _presenter = widget.presenter ?? WorkoutStreakPresenter();
    _presenter.onStreakUpdated = () {
      if (mounted) setState(() {});
    };
    _presenter.startListening();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _presenter.stopListening();
    super.dispose();
  }

  // Recalculate when the app comes back to the foreground, so a phone left
  // open overnight doesn't keep showing yesterday's streak.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _presenter.refresh();
  }

  void _retry() {
    _presenter.stopListening();
    _presenter.startListening();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (!_presenter.hasLoaded) {
      return Center(
        child: _presenter.error != null
            ? TextButton(onPressed: _retry, child: const Text('Tap to retry'))
            : const CircularProgressIndicator(),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          _buildFire(context),
          const SizedBox(height: 12),
          Text(
            _presenter.headline,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _presenter.message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          _buildRecentDays(context),
        ],
      ),
    );
  }

  Widget _buildFire(BuildContext context) {
    final height = _fireHeight * _presenter.imageScale;
    // Decode the large PNGs at display size instead of full resolution.
    final pixelHeight = (height * MediaQuery.devicePixelRatioOf(context))
        .round();
    // Always take the full fire height and sit the image on the bottom, so a
    // smaller flame keeps the same base line and the text below doesn't move.
    return SizedBox(
      height: _fireHeight,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Image.asset(
          _presenter.imagePath,
          height: height,
          cacheHeight: pixelHeight,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  // One row of 5 boxes, each with its weekday letter above it. The rightmost
  // box is today and has a thicker outline.
  Widget _buildRecentDays(BuildContext context) {
    final days = _presenter.recentDays;
    final letters = _presenter.recentDayLetters;
    final outline = Theme.of(context).colorScheme.outlineVariant;

    Widget box(bool done, {required bool isToday}) => Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: done ? Colors.green : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isToday ? Colors.green.shade800 : outline,
          width: isToday ? 2 : 1,
        ),
      ),
      child: done
          ? const Icon(Icons.check, size: 22, color: Colors.white)
          : null,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < days.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  letters[i],
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: i == days.length - 1
                        ? FontWeight.w700
                        : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 4),
                box(days[i], isToday: i == days.length - 1),
              ],
            ),
          ),
      ],
    );
  }
}
