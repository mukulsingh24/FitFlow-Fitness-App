import 'dart:math';
import 'package:flutter/material.dart';
import '../main/workout.dart';
import '../main/weight.dart';
import '../main/bmi.dart';
import 'progress.dart';
import 'meals.dart';
import 'hydration.dart';
import 'journal.dart';
import 'language.dart';
import 'ui.dart';

RowData workoutDraft(Journal j, String input) {
  const days = ['Push', 'Pull', 'Legs'];
  final last = j.workouts
      .where(
        (e) =>
            e['workout_date'].compareTo(j.today) <= 0 &&
            days.contains(e['workout_day']),
      )
      .firstOrNull;
  final selected =
      days
          .where((d) => input.toLowerCase().contains(d.toLowerCase()))
          .firstOrNull ??
      days[(days.indexOf(last?['workout_day'] ?? '') + 1) % 3];
  final focus = j.goals['focus'];
  final reps = focus == 'Strength'
      ? 5
      : focus == 'Muscle'
      ? 10
      : 8;
  final home = RegExp('home|no equipment|bodyweight').hasMatch(input);
  final names = home
      ? const {
          'Push': ['Wall push ups', 'Incline push ups', 'Shoulder taps'],
          'Pull': ['Prone Y raises', 'Reverse snow angels', 'Prone W raises'],
          'Legs': ['Bodyweight squats', 'Glute bridges', 'Calf raises'],
        }[selected]!
      : exerciseLibrary[selected]!.take(input.contains('quick') ? 2 : 3);
  return {
    'split': 'Push Pull Legs',
    'workout_day': selected,
    'workout_date': j.today,
    'exercises': [
      for (final (i, n) in names.indexed)
        {
          'id': i,
          'name': n,
          'sets': List.generate(
            last == null ? 2 : 3,
            (_) => {'weight': 0.0, 'reps': reps},
          ),
        },
    ],
  };
}

List<RowData> suggestedFoods(Journal j, String query) {
  final diet = query.contains('vegan')
      ? 'Vegan'
      : query.contains('vegetarian') || query.contains('veg ')
      ? 'Vegetarian'
      : j.goals['diet'];
  final t = totals(j.meals(j.today));
  final left = max(0, j.goals['kcal'] - t['kcal']);
  final protein = max(0, j.goals['protein'] - t['protein']);
  final eaten = j.meals(j.today).map((e) => e['name']).toSet();
  final limit = RegExp(r'(?:under|below|within) (\d+)').firstMatch(query);
  final cap = limit == null ? left : (int.tryParse(limit[1]!) ?? left);
  final pick = j.foods.where((e) {
    final n = e['name'];
    if (!['Indian', 'Basics'].contains(e['source']) || e['kcal'] > cap) {
      return false;
    }
    if (diet == 'Vegan') {
      return [
        'Tofu',
        'Chickpeas',
        'Almonds',
        'Peanuts',
        'Banana',
        'Oats',
        'Apple',
        'Rice',
        'Avocado',
      ].contains(n);
    }
    if (diet == 'Vegetarian' &&
        RegExp(
          'chicken|egg|mutton|hamburger',
          caseSensitive: false,
        ).hasMatch(n)) {
      return false;
    }
    return !['Ice cream', 'French fries', 'Hamburger', 'Pizza'].contains(n);
  }).toList();
  double score(RowData f) {
    final target = min(cap, query.contains('snack') ? 200 : 450);
    final need = query.contains('protein') ? 35 : min(30, protein);
    return (f['kcal'] - target).abs() / 100 +
        (f['protein'] - need).abs() / 5 +
        (eaten.contains(f['name']) ? 5 : 0);
  }

  pick.sort((a, b) => score(a).compareTo(score(b)));
  return pick.take(3).toList();
}

double servingCount(String query, RowData f) {
  final n = RegExp(
    r'\b(\d+(?:\.\d+)?)\s*(g\b|grams?\b|ml\b|servings?\b|x\b)?',
  ).firstMatch(query);
  if (n == null) return 1;
  final amount = parse(n[1]!, max: 10000);
  if (amount == null) return 1;
  final unit = f['unit'] as String;
  if (['g', 'gram', 'grams', 'ml'].contains(n[2])) {
    final size = RegExp(r'(\d+)\s*(g|ml)\b').firstMatch(unit);
    if (size == null) return 1;
    final count = amount / int.parse(size[1]!);
    return count > 0 && count <= 100 ? count : 1;
  }
  final multiple = RegExp(
    r'^(\d+) (?:medium |small |large )?',
  ).firstMatch(unit);
  if (n[2] == null && multiple != null && int.parse(multiple[1]!) < 10) {
    return amount / int.parse(multiple[1]!);
  }
  return amount <= 100 ? amount : 1;
}

class Coach extends StatefulWidget {
  final Journal j;
  final ValueChanged<int> go;
  const Coach(this.j, this.go, {super.key});
  @override
  State<Coach> createState() => _CoachState();
}

typedef Reply = ({
  String text,
  String? button,
  VoidCallback? action,
  bool user,
});

class _CoachState extends State<Coach> {
  final language = Language(),
      input = TextEditingController(),
      scroll = ScrollController();
  bool busy = false;
  final messages = <Reply>[];
  Journal get j => widget.j;
  @override
  void dispose() {
    scroll.dispose();
    input.dispose();
    super.dispose();
  }

  void bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (scroll.hasClients) {
      scroll.animateTo(
        scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  });
  void reply(String text, [String? button, VoidCallback? action]) {
    if (!mounted) return;
    setState(
      () => messages.add((
        text: text,
        button: button,
        action: action,
        user: false,
      )),
    );
    bottom();
  }

  Future<void> send(String question) async {
    final q = question.trim().toLowerCase();
    if (busy || q.isEmpty) return;
    input.clear();
    setState(() {
      busy = true;
      messages.add((
        text: question.trim(),
        button: null,
        action: null,
        user: true,
      ));
    });
    bottom();
    try {
      final foodOptions =
          j.foods
              .where(
                (e) =>
                    q.contains(e['name'].toLowerCase()) &&
                    ![
                      'water',
                      'tea',
                      'coffee',
                      'salt',
                      'oil',
                      'diet',
                      'ice',
                    ].contains(e['name'].toLowerCase()),
              )
              .where(
                (e) => RegExp(
                  '\\b${RegExp.escape(e['name'].toLowerCase())}s?\\b',
                ).hasMatch(q),
              )
              .toList()
            ..sort((a, b) => b['name'].length.compareTo(a['name'].length));
      if (foodOptions.isNotEmpty && !q.contains('workout')) {
        final f = foodOptions.first;
        final qty = servingCount(q, f);
        reply(
          "${f['name']} · ${f['unit']} per serving\n${fmt(qty)} serving(s) ≈ ${(qty * f['kcal']).round()} kcal and ${fmt(qty * f['protein'])} g protein.",
          'Review portion',
          () => addMeal(
            context,
            j,
            item: f,
            qty: qty,
            planned: q.contains('plan'),
            slot: slots.where((s) => q.contains(s.toLowerCase())).firstOrNull,
          ),
        );
        return;
      }
      // Keep the displayed shortcuts deterministic and route free text with MiniLM.
      final intent =
          const {
            'plan a workout': 'train',
            'build a quick home workout': 'train',
            'suggest a meal': 'suggest',
            'suggest a high protein dinner': 'suggest',
            'protein left?': 'nutrition',
            'log 250 ml water': 'water',
            'show my prs': 'records',
            'set goals': 'goals',
            'show my progress this month': 'progress',
          }[q] ??
          await language.intent(q);
      if (!mounted) return;
      final t = totals(j.meals(j.today));
      final goals = j.goals;
      final protein = max(0, goals['protein'] - t['protein']).round();
      switch (intent) {
        case 'train':
          final draft = workoutDraft(j, q);
          final exercises = draft['exercises'] as List;
          final sets = exercises.first['sets'] as List;
          reply(
            "${draft['workout_day']} day · ${goals['focus']}\n${sets.length} sets of ${sets.first['reps']} reps each\n${exercises.map((e) => '• ${e['name']}').join('\n')}\n\nI rotate push, pull and legs using your history. Choose a comfortable load and edit the plan before finishing.",
            'Open workout plan',
            () async {
              await open(
                context,
                WorkoutScreen(workoutToEdit: draft, changed: j.refresh),
              );
              await j.refresh();
            },
          );
        case 'suggest':
          final options = suggestedFoods(j, q);
          if (options.isEmpty) {
            reply(
              'No matching serving within that calorie range. You can adjust portions in Meals.',
              'Open meals',
              () => widget.go(2),
            );
            break;
          }
          reply(
            'You have $protein g left on your protein target. Here are options based on your preferences and remaining calories. Check ingredients for dietary restrictions.',
          );
          for (final f in options) {
            reply(
              "${f['name']} · ${f['unit']}\n${f['kcal'].round()} kcal  ·  ${fmt(f['protein'])} g protein",
              'Plan this food',
              () => addMeal(
                context,
                j,
                item: f,
                planned: true,
                slot: slots
                    .where((s) => q.contains(s.toLowerCase()))
                    .firstOrNull,
              ),
            );
          }
        case 'nutrition':
          reply(
            "Today you’ve logged ${t['kcal']!.round()} of ${goals['kcal']} kcal.\n${[for (final k in nutrients.skip(1)) '${fmt(t[k]!)} / ${goals[k]} g $k'].join('\n')}",
            'Add food',
            () => addMeal(context, j),
          );
        case 'food':
        case 'photo':
        case 'barcode':
          reply(
            'Review the serving and meal before logging.',
            'Find food',
            () => addMeal(
              context,
              j,
              start: intent == 'photo'
                  ? 'camera'
                  : intent == 'barcode'
                  ? 'barcode'
                  : null,
            ),
          );
        case 'goals':
          reply(
            'Your current focus is ${goals['focus']}. You’re aiming for ${goals['sessions']} days a week.',
            'Change goals',
            () => goalsSheet(context, j),
          );
        case 'reminder':
          reply(
            'Pick a time for your daily water check.',
            'Set reminder',
            () => reminder(context, j),
          );
        case 'water':
          final m = RegExp(
            r'(\d+(?:\.\d+)?)\s*(ml|litres?|liters?|l)\b',
          ).firstMatch(q);
          final amount = m == null
              ? 250
              : ((parse(m[1]!, max: 5000) ?? 0) * (m[2] == 'ml' ? 1 : 1000))
                    .round();
          reply(
            'You’ve logged ${j.ml} ml of 3,000 ml today.',
            'Review $amount ml',
            () => waterSheet(context, j, amount: amount),
          );
        case 'weight':
          reply(
            j.weights.isEmpty
                ? 'No weight logged yet.'
                : 'Last weight • ${j.weights.first['weight']} kg',
            'Weight history',
            () async {
              await open(context, const WeightScreen());
              await j.refresh();
            },
          );
        case 'measure':
          reply(
            'Track six measurements over time.',
            'Log measurement',
            () => measure(context, j),
          );
        case 'bmi':
          reply(
            'Use your height and weight to calculate BMI.',
            'Open calculator',
            () async {
              await open(context, const BmiCalculatorScreen());
              await j.refresh();
            },
          );
        case 'max':
          reply(
            'Enter the weight and reps from a recent set.',
            'Estimate 1RM',
            () => calculator(context),
          );
        case 'progress':
        case 'records':
          final stats = Stats(
            j.workouts
                .where((e) => e['workout_date'].compareTo(j.today) <= 0)
                .toList(),
            j.today.substring(0, 7),
            'Volume',
          );
          final best =
              stats.records.values
                  .where((e) => q.contains(e.name.toLowerCase()))
                  .firstOrNull ??
              stats.records.values.firstOrNull;
          reply(
            'This month • ${stats.sessions} sessions, ${stats.reps} reps and ${fmt(stats.volume)} kg lifted.${best == null ? '' : '\n${best.name} PR • ${fmt(best.kg)} kg × ${best.reps}'}',
            'View charts',
            () => widget.go(3),
          );
        default:
          reply(
            'I can help with FitFlow tasks like planning a push day, logging a roti or checking protein. Try one of the shortcuts.',
          );
      }
    } finally {
      if (mounted) setState(() => busy = false);
      bottom();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
        child: heading(
          'Flow coach',
          size: 31,
          action: orb(Icons.auto_awesome, color: lime),
        ),
      ),
      Expanded(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.all(18),
          children: [
            panel([
              label('On-device assistant', lime),
              gap(),
              Text(
                'What do you want to work on?',
                style: type(26, Colors.white),
              ),
              gap(),
              note(
                'Ask about your logs, plan training or find a meal. Review each action before it’s saved.',
                color: Colors.white,
              ),
            ], color: ink),
            gap(),
            if (messages.isEmpty) ...[
              gap(8),
              label('Try asking'),
              gap(10),
              panel([
                for (final example in [
                  (
                    Icons.fitness_center_rounded,
                    'Build a quick home workout',
                    lime,
                  ),
                  (
                    Icons.restaurant_rounded,
                    'Suggest a high protein dinner',
                    peach,
                  ),
                  (Icons.water_drop_outlined, 'Log 250 ml water', sky),
                  (
                    Icons.insights_rounded,
                    'Show my progress this month',
                    lilac,
                  ),
                ])
                  rowLink(
                    example.$1,
                    example.$2,
                    '',
                    () => send(example.$2),
                    color: example.$3,
                    end: const Icon(Icons.north_east_rounded, size: 17),
                  ),
              ], padding: 10),
            ],
            for (final m in messages)
              Align(
                alignment: m.user
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .8,
                  ),
                  decoration: BoxDecoration(
                    color: m.user ? lime : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.text,
                        style: type(
                          15,
                          ink,
                          FontWeight.w600,
                        ).copyWith(height: 1.5),
                      ),
                      if (m.action != null) ...[
                        gap(10),
                        actionButton(m.button!, Icons.arrow_forward, m.action),
                      ],
                    ],
                  ),
                ),
              ),
            if (busy) const LinearProgressIndicator(),
          ],
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final s in [
              'Plan a workout',
              'Suggest a meal',
              'Protein left?',
              'Log 250 ml water',
              'Show my PRs',
              'Set goals',
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(s),
                  onPressed: busy ? null : () => send(s),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: TextField(
          controller: input,
          textInputAction: TextInputAction.send,
          onSubmitted: send,
          maxLength: 400,
          decoration: InputDecoration(
            counterText: '',
            fillColor: Colors.white,
            hintText: 'Ask your coach…',
            suffixIcon: IconButton.filled(
              onPressed: busy ? null : () => send(input.text),
              icon: const Icon(Icons.arrow_upward, color: Colors.white),
            ),
          ),
        ),
      ),
    ],
  );
}
