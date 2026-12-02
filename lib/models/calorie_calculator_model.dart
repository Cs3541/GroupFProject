class CalorieProfile {
  const CalorieProfile({
    required this.label,
    required this.met,
    required this.compendiumCode,
  });

  final String label;
  final double met;
  final String compendiumCode;
}

class CalorieCalculator {
  static const profiles = <String, CalorieProfile>{
    'resistance_general': CalorieProfile(
      label: 'General resistance training',
      met: 3.5,
      compendiumCode: '02054',
    ),
    'calisthenics_moderate': CalorieProfile(
      label: 'Calisthenics (moderate effort)',
      met: 3.8,
      compendiumCode: '02022',
    ),
    'walking_moderate': CalorieProfile(
      label: 'Walking (level, 2.8–3.4 mph)',
      met: 3.8,
      compendiumCode: '17190',
    ),
    'jogging_general': CalorieProfile(
      label: 'Jogging (self-selected pace)',
      met: 7.5,
      compendiumCode: '12020',
    ),
    'running_5_mph': CalorieProfile(
      label: 'Running (5.0–5.2 mph)',
      met: 8.5,
      compendiumCode: '12030',
    ),
    'cycling_stationary_90_100w': CalorieProfile(
      label: 'Stationary bike (90–100 watts)',
      met: 6.0,
      compendiumCode: '01220',
    ),
    'elliptical_moderate': CalorieProfile(
      label: 'Elliptical (moderate effort)',
      met: 5.0,
      compendiumCode: '02048',
    ),
  };

  static const categoryDefaults = <String, String>{
    'strength': 'resistance_general',
  };

  static const exerciseOverrides = <String, String?>{};

  static String? profileIdFor({
    required String exerciseId,
    required String? category,
  }) {
    if (exerciseOverrides.containsKey(exerciseId)) {
      return exerciseOverrides[exerciseId];
    }

    return categoryDefaults[category?.trim().toLowerCase()];
  }

  static double activeKcal({
    required double bodyWeightKg,
    required double met,
    required int durationSeconds,
  }) {
    if (!bodyWeightKg.isFinite || bodyWeightKg <= 0) {
      throw ArgumentError('Enter a valid body weight.');
    }

    if (!met.isFinite || met < 1 || durationSeconds < 0) {
      throw ArgumentError('Enter valid activity information.');
    }

    return (met - 1) *
        3.5 *
        bodyWeightKg /
        200 *
        (durationSeconds / 60.0);
  }

  static Map<String, dynamic> estimateSteps({
    required int steps,
    required double? bodyWeightKg,
    required double? heightCm,
  }) {
    final details = <String, dynamic>{
      'bodyWeightKgAtSave':
          bodyWeightKg != null && bodyWeightKg.isFinite && bodyWeightKg > 0
              ? bodyWeightKg
              : null,
      'heightCmAtSave':
          heightCm != null && heightCm.isFinite && heightCm > 0
              ? heightCm
              : null,
      'stepLengthMUsed': null,
      'stepLengthHeightFactor': 0.414,
      'estimatedDistanceKm': null,
      'activeKcalPerKgKm': 0.5,
      'estimatedActiveKcal': null,
      'calorieProfileId': 'level_walking_steps',
      'calculationVersion': 'steps-level-walking-v1',
    };

    Map<String, dynamic> unavailable(String reason) {
      return {
        ...details,
        'calorieEstimateStatus': reason,
      };
    }

    if (steps < 0) {
      return unavailable('invalid_steps');
    }

    if (steps == 0) {
      return {
        ...details,
        'calorieEstimateStatus': 'estimated',
        'estimatedDistanceKm': 0.0,
        'estimatedActiveKcal': 0.0,
      };
    }

    if (bodyWeightKg == null ||
        !bodyWeightKg.isFinite ||
        bodyWeightKg <= 0) {
      return unavailable('missing_body_weight');
    }

    if (heightCm == null || !heightCm.isFinite || heightCm <= 0) {
      return unavailable('missing_height');
    }

    final stepLengthM = heightCm / 100 * 0.414;
    final distanceKm = steps * stepLengthM / 1000;
    final calories = 0.5 * bodyWeightKg * distanceKm;

    if (!stepLengthM.isFinite ||
        !distanceKm.isFinite ||
        !calories.isFinite) {
      return unavailable('invalid_calculation');
    }

    return {
      ...details,
      'calorieEstimateStatus': 'estimated',
      'stepLengthMUsed': stepLengthM,
      'estimatedDistanceKm': distanceKm,
      'estimatedActiveKcal': calories,
    };
  }

  static Map<String, dynamic> estimateRoutine({
    required double? bodyWeightKg,
    required int durationSeconds,
    required List<String?> profileIds,
    String durationBasis = 'elapsed_session',
  }) {
    final details = <String, dynamic>{
      'bodyWeightKgAtSave': null,
      'durationSecondsUsed': durationSeconds,
      'durationBasis': durationBasis,
      'calorieProfileId': null,
      'compendiumCode': null,
      'metUsed': null,
      'estimatedActiveKcal': null,
      'calculationVersion': 'met-active-v1',
      'metSource': '2024 Adult Compendium',
    };

    Map<String, dynamic> unavailable(String reason) {
      return {
        ...details,
        'calorieEstimateStatus': reason,
      };
    }

    if (bodyWeightKg == null ||
        !bodyWeightKg.isFinite ||
        bodyWeightKg <= 0) {
      return unavailable('missing_body_weight');
    }

    details['bodyWeightKgAtSave'] = bodyWeightKg;

    if (durationSeconds <= 0) {
      return unavailable('invalid_duration');
    }

    if (profileIds.isEmpty) {
      return unavailable('no_performed_exercises');
    }

    if (profileIds.any(
      (id) => id == null || !profiles.containsKey(id),
    )) {
      return unavailable('unmapped_exercise');
    }

    final uniqueIds = profileIds.toSet();

    if (uniqueIds.length != 1) {
      return unavailable('mixed_profiles');
    }

    final profileId = uniqueIds.single!;
    final profile = profiles[profileId]!;

    final calories = activeKcal(
      bodyWeightKg: bodyWeightKg,
      met: profile.met,
      durationSeconds: durationSeconds,
    );

    if (!calories.isFinite) {
      return unavailable('invalid_calculation');
    }

    return {
      ...details,
      'calorieEstimateStatus': 'estimated',
      'calorieProfileId': profileId,
      'compendiumCode': profile.compendiumCode,
      'metUsed': profile.met,
      'estimatedActiveKcal': calories,
    };
  }
}