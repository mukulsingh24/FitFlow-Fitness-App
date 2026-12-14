const rotation = ['Push', 'Pull', 'Legs'];

const Map<String, List<String>> exerciseLibrary = {
  'Push': [
    'Bench Press',
    'Incline Dumbbell Press',
    'Machine Shoulder Press',
    'Dumbbell Lateral Raises',
    'Rope Pushdown',
    'Overhead Tricep Extension',
    'Chest Fly',
    'Push Ups',
  ],

  'Pull': [
    'Wide Grip Lat Pulldown',
    'Seated Cable Row',
    'Chest Supported Row',
    'EZ Bar Curl',
    'Wrist Twist',
    'Face Pull',
    'Hammer Curl',
    'Pull Ups',
  ],

  'Legs': [
    'Squat',
    'Wide Stance Leg Press',
    'Leg Extension',
    'Weighted Lunges',
    'Calf Raises',
    'Leg Curl',
    'Romanian Deadlift',
    'Hip Thrust',
  ],

  'Chest': [
    'Bench Press',
    'Incline Dumbbell Press',
    'Decline Bench Press',
    'Chest Press Machine',
    'Cable Fly',
    'Pec Deck',
    'Push Ups',
  ],

  'Back': [
    'Lat Pulldown',
    'Seated Cable Row',
    'Barbell Row',
    'Chest Supported Row',
    'Single Arm Dumbbell Row',
    'Pull Ups',
    'Face Pull',
  ],

  'Arms': [
    'Barbell Curl',
    'Dumbbell Curl',
    'Hammer Curl',
    'Preacher Biceps Curl',
    'Rope/Bar Pushdown',
    'Skull Crushers',
    'Preacher Hammer Curl',
    'Overhead Tricep Extension',
    'Reverse Grip Curl',
  ],

  'Abs': [
    'Crunches',
    'Cable Crunch',
    'Leg Raises',
    'Hanging Leg Raises',
    'Plank',
    'Russian Twist',
    'Ab Wheel Rollout',
  ],
  'Shoulders': [
    'Shoulder Press',
    'Lateral Raises',
    'Reverse Fly',
    'Overhead Press',
    'Dumbbell Shoulder Press',
    'Arnold Press',
    'Front Raises',
    'Cable Lateral Raise',
    'Machine Shoulder Press',
    'Shrugs',
  ],

  'Biceps': ['Dumbbell Curl', 'Hammer Curl', 'Preacher Biceps Curl'],
  'Triceps': ['Rope Pushdown', 'Overhead Tricep Extension', 'Skull Crushers'],
  'Glutes': ['Hip Thrust', 'Romanian Deadlift', 'Weighted Lunges'],
  'Quads': ['Leg Extension', 'Squat', 'Wide Stance Leg Press'],
  'Hamstrings': ['Leg Curl', 'Romanian Deadlift', 'Glute Bridge'],
  'Calves': ['Calf Raises', 'Seated Calf Raises', 'Single Leg Calf Raises'],
  'Rest': ['Rest Day Log'],
};

const homeExercises = {
  'Push': ['Wall push ups', 'Incline push ups', 'Shoulder taps'],
  'Pull': ['Prone Y raises', 'Reverse snow angels', 'Prone W raises'],
  'Legs': ['Bodyweight squats', 'Glute bridges', 'Calf raises'],
  'Chest': ['Push ups', 'Wide push ups', 'Incline push ups'],
  'Back': ['Reverse snow angels', 'Prone W raises', 'Prone Y raises'],
  'Shoulders': ['Pike push ups', 'Shoulder taps', 'Arm circles'],
  'Arms': [
    'Close grip push ups',
    'Self-resisted curls',
    'Wall triceps extensions',
  ],
  'Biceps': [
    'Self-resisted curls',
    'Self-resisted hammer curls',
    'Palm-up resisted curls',
  ],
  'Triceps': [
    'Wall triceps extensions',
    'Close grip push ups',
    'Kneeling triceps extensions',
  ],
  'Abs': ['Crunches', 'Dead bugs', 'Bicycle crunches'],
  'Glutes': ['Glute bridges', 'Donkey kicks', 'Fire hydrants'],
  'Quads': ['Reverse lunges', 'Bodyweight squats', 'Split squats'],
  'Hamstrings': [
    'Bridge walkouts',
    'Single leg bridges',
    'Bodyweight good mornings',
  ],
  'Calves': ['Calf raises', 'Single leg calf raises', 'Bent knee calf raises'],
};

const _aliases = {
  'push': 'Push',
  'pull': 'Pull',
  'leg': 'Legs',
  'legs': 'Legs',
  'lower body': 'Legs',
  'shoulder': 'Shoulders',
  'shoulders': 'Shoulders',
  'delts': 'Shoulders',
  'deltoids': 'Shoulders',
  'chest': 'Chest',
  'pecs': 'Chest',
  'back': 'Back',
  'lats': 'Back',
  'arm': 'Arms',
  'arms': 'Arms',
  'abs': 'Abs',
  'core': 'Abs',
  'abdominals': 'Abs',
  'biceps': 'Biceps',
  'bicep': 'Biceps',
  'triceps': 'Triceps',
  'tricep': 'Triceps',
  'glute': 'Glutes',
  'glutes': 'Glutes',
  'quad': 'Quads',
  'quads': 'Quads',
  'hamstrings': 'Hamstrings',
  'hamstring': 'Hamstrings',
  'calves': 'Calves',
  'calf': 'Calves',
};
final _groups = RegExp(r'\b(' + _aliases.keys.join('|') + r')\b');

List<String> requestedGroups(String query) {
  final text = query.toLowerCase().replaceAll('-', ' ');
  final groups = <String>{
    for (final match in _groups.allMatches(text)) _aliases[match[0]]!,
  };
  if (groups.isEmpty &&
      RegExp(r'\b(full|whole|cross) ?body\b').hasMatch(text)) {
    groups.addAll(rotation);
  }
  if (text.contains('upper body')) {
    groups.addAll(['Chest', 'Back', 'Shoulders']);
  }
  return groups.toList();
}

bool isTrainingRequest(String query) {
  final text = query.toLowerCase();
  if (RegExp(
    r'\b(measure\w*|records?|prs?|progress|history|stats|1rm|meal|food|protein|calories|pain|injury|injured)\b',
  ).hasMatch(text)) {
    return false;
  }
  final groups = requestedGroups(text);
  return groups.length >= 2 ||
      (groups.isNotEmpty &&
          (RegExp(
                r'\b(workout|train|gym|session|day|exercises?|routine|plan|home)\b',
              ).hasMatch(text) ||
              _aliases.containsKey(text.trim())));
}

String splitFor(List<String> groups) => groups.length > 1
    ? 'Mixed'
    : rotation.contains(groups.single)
    ? 'Push Pull Legs'
    : 'Body Part Split';

// WorkoutCreate accepts up to 50 characters for the session name.
String sessionName(List<String> groups) {
  final name = groups.join(' + ');
  return name.length > 50 ? 'Full body' : name;
}

List<String> exercisesFor(String day) {
  final groups = day == 'Full body' ? homeExercises.keys : day.split(' + ');
  return {
    for (final group in groups) ...?exerciseLibrary[group],
    for (final group in groups) ...?homeExercises[group],
  }.toList();
}

List<String> planExercises(List<String> groups, String query) {
  final home = RegExp(
    r'\b(home|no equipment|without equipment|body ?weight)\b',
  ).hasMatch(query);
  final library = home ? homeExercises : exerciseLibrary;
  final quick = RegExp(r'\b(quick|short)\b').hasMatch(query);
  final perGroup = groups.length == 1
      ? (quick ? 2 : 3)
      : (quick || groups.length > 3 ? 1 : 2);
  // Keep even a short session balanced across the requested groups.
  final names = <String>{};
  for (int round = 0; round < perGroup; round++) {
    for (final group in groups) {
      final next = library[group]!.where((n) => !names.contains(n)).firstOrNull;
      if (next != null) names.add(next);
    }
  }
  return names.toList();
}
