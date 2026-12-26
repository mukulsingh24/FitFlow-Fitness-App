import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:client/v2/coach.dart';
import 'package:client/v2/journal.dart';
import 'package:client/v2/meals.dart';
import 'package:client/v2/language.dart';
import 'package:client/v2/progress.dart';
import 'package:client/v2/food_finder.dart';
import 'package:client/v2/today.dart';
import 'package:client/v2/ui.dart';
import 'package:client/main/main_navigation.dart';
import 'package:client/main/workout.dart';
import 'package:client/main/water.dart';
import 'package:client/auth/login.dart';
import 'package:client/auth/register.dart';
import 'package:client/v2/hydration.dart';
import 'package:client/v2/training.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class MealJournal extends Journal {
  MealJournal() : super('meal-test');
  final log = <RowData>[];

  @override
  Iterable<RowData> rows(String kind) => kind == 'meal' ? log : [];

  @override
  Future<void> write(RowData? data, {String? key}) async {
    log.add(data!);
  }
}

class Sample extends Journal {
  Sample() : super('fixture');
  @override
  Future<List> fetchWater() async => water;
  @override
  DateTime get now => DateTime(2026, 12, 14, 8);
  @override
  Iterable<RowData> rows(String kind) => kind == 'meal'
      ? [
          for (final name in [
            'Masala dosa',
            'Rice',
            'Palak paneer',
            'Chicken tikka',
            'Banana',
            'Moong dal',
          ])
            {
              ...foods.firstWhere((f) => f['name'] == name),
              'qty': 1.0,
              'day': today,
              'key': name,
              'slot': name == 'Masala dosa' ? 'Breakfast' : 'Lunch',
              'planned': name == 'Moong dal',
            },
        ]
      : [];
}

Map<String, dynamic> session(int d, int weight) => {
  'workout_day': 'Push',
  'workout_date': day(DateTime(2026, 12, d)),
  'created_at': '2026-12-14',
  'exercises': [
    {
      'name': 'Bench Press',
      'sets': List.generate(3, (_) => {'weight': weight, 'reps': 8}),
    },
  ],
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Sample j;
  setUpAll(() async {
    j = Sample()
      ..foods = await loadFoods()
      ..name = 'Mukul'
      ..water = [
        {
          'id': 1,
          'amount_ml': 1850,
          'logged_at': '2026-12-14',
          'created_at': '2026-12-14',
        },
      ]
      ..workouts = [
        session(14, 75),
        session(12, 70),
        session(9, 60),
        session(6, 65),
        session(1, 55),
      ];
    await (FontLoader(
      'Manrope',
    )..addFont(rootBundle.load('assets/manrope.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  test('menu portions are complete, positive and scaled', () {
    expect(j.foods.any((f) => f['source'] == 'USDA'), isFalse);
    expect(
      j.foods.where((f) => f['source'] == 'Indian').length,
      greaterThan(150),
    );
    expect(
      j.foods.where((f) => f['source'] == 'Basics').length,
      greaterThanOrEqualTo(100),
    );
    for (final group in [
      'KFC',
      'McDonald’s',
      'Burger King',
      'Pizza Hut',
      'Indian',
    ]) {
      expect(
        j.foods.where((e) => e['source'] == group).length,
        greaterThan(20),
      );
    }
    for (final f in j.foods) {
      for (final k in nutrients) {
        expect(f[k], greaterThanOrEqualTo(0));
      }
    }
    final meal = j.foods.first;
    expect(
      totals([
        {...meal, 'qty': 1.5, 'planned': false},
        {...meal, 'qty': 4, 'planned': true},
      ])['protein'],
      closeTo(meal['protein'] * 1.5, 0.01),
    );
  });
  test('find everyday foods by name, spelling and word order', () {
    for (final (query, expected) in [
      ('rice', 'Rice'),
      ('rice brown', 'Brown rice'),
      ('oats', 'Oats'),
      ('Butter', 'Butter'),
      ('peanut-butter', 'Peanut butter'),
      ('  WHEY   protein ', 'Whey protein'),
      ('chapati', 'Roti'),
      ('dahi', 'Curd'),
      ('bhindi', 'Bhindi masala'),
      ('dal chawal', 'Dal chawal'),
    ]) {
      expect(
        searchFoods(j.foods, query).first['name'],
        expected,
        reason: query,
      );
    }
    final whey = searchFoods(j.foods, 'whey').first;
    expect(servingCount('45g whey protein', whey), 1.5);
  });
  test('coach tokenizer', () async {
    final vocab = const LineSplitter().convert(
      await rootBundle.loadString('assets/vocab.txt'),
    );
    final ids = tokenize('Hello world', {
      for (final (i, t) in vocab.indexed) t: i,
    });
    expect(ids, [101, 7592, 2088, 102]);
  });
  test('serving conversion and direct commands', () {
    expect(
      servingCount('2 idlis', j.foods.firstWhere((e) => e['name'] == 'Idli')),
      1,
    );
    expect(
      servingCount('60g rice', j.foods.firstWhere((e) => e['name'] == 'Rice')),
      0.5,
    );
    expect(fallback('log my water'), 'water');
    expect(fallback('show my PRs'), 'records');
    expect(fallback('estimate calories'), 'nutrition');
  });
  test('PR across months, monthly volume and 1RM', () {
    final stats = Stats([session(1, 60), session(0, 80)], '2026-12', 'Volume');
    expect(stats.volume, 1440);
    expect(stats.sessions, 1);
    expect(stats.records['bench press']!.kg, 80);
    expect(oneRepMax(60, 1), 60);
    expect(oneRepMax(60, 5), 70);
  });
  test(
    'coach uses training history, equipment, food preferences and energy limit',
    () {
      expect(workoutDraft(j, 'next workout')['workout_day'], 'Pull');
      expect(
        workoutDraft(j, 'legs at home')['exercises'].first['name'],
        'Bodyweight squats',
      );
      final foods = suggestedFoods(j, 'vegan under 150');
      expect(foods, isNotEmpty);
      expect(foods.every((f) => f['kcal'] <= 150), true);
    },
  );
  test('coach covers each requested group in one editable session', () {
    for (final (query, groups) in [
      ('I want to do shoulders and legs same day', ['Shoulders', 'Legs']),
      ('quick home chest + back + core', ['Chest', 'Back', 'Abs']),
      ('Legs & Delts + shoulders', ['Legs', 'Shoulders']),
      ('biceps and triceps', ['Biceps', 'Triceps']),
      ('full body workout', rotation),
    ]) {
      expect(explicitIntent(query), 'train');
      final draft = workoutDraft(j, query);
      expect(draft['workout_day'], groups.join(' + '));
      expect(draft['workout_date'], j.today);
      final names = [for (final e in draft['exercises']) e['name']];
      final library = query.contains('home') ? homeExercises : exerciseLibrary;
      for (final g in groups) {
        expect(names.any(library[g]!.contains), isTrue, reason: g);
      }
      expect(exercisesFor(draft['workout_day']), containsAll(names));
      expect(names.toSet().length, names.length);
    }
    expect(explicitIntent('chest and arm measurements'), isNot('train'));
    expect(explicitIntent('show my shoulder press PR'), 'records');
  });
  testWidgets('choose an hourly reminder inside Water Tracker', (tester) async {
    final journal = Journal('test')..reminderInterval = 3;
    await tester.pumpWidget(
      MaterialApp(
        theme: fitTheme(),
        home: Scaffold(body: WaterReminders(journal)),
      ),
    );
    await tester.tap(find.text('Every 3 hours'));
    await tester.pumpAndSettle();
    expect(find.text('Turn off reminders'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Every hour').last);
    await tester.pumpAndSettle();
    expect(find.text('Every hour'), findsOneWidget);
    expect(journal.reminderInterval, 3);
  });
  for (final size in [const Size(390, 844), const Size(320, 640)]) {
    testWidgets('V2 screens at ${size.width}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      void go(int i) {}
      for (final (i, body) in <Widget>[
        Today(j, go),
        WorkoutScreen(history: j.workouts, coach: () {}),
        Meals(j),
        Progress(j),
        Coach(j, go),
        const LoginScreen(),
        FoodFinder(j),
        WorkoutScreen(
          history: const [],
          workoutToEdit: workoutDraft(j, 'shoulders and legs'),
        ),
        const RegisterScreen(),
        WaterTrackerScreen(j),
      ].indexed) {
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: fitTheme(),
            home: RepaintBoundary(
              key: key,
              child: Scaffold(
                body: body,
                bottomNavigationBar: i < 5 ? FitTabs(i, go) : null,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (i == 0) {
          await tester.runAsync(() async {
            for (final f in ['train.png', 'mark.png']) {
              await precacheImage(AssetImage('assets/$f'), key.currentContext!);
            }
          });
          await tester.pumpAndSettle();
        }

        if (size.width == 390 && const bool.fromEnvironment('PREVIEWS')) {
          await tester.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject() as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              'build/screen$i.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    });
  }
  testWidgets('change muscle groups and exercise details from a coach plan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: fitTheme(),
        home: Scaffold(body: Coach(j, (_) {})),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Train shoulders and legs today'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Open workout plan'));
    await tester.tap(find.text('Open workout plan'));
    await tester.pumpAndSettle();
    expect(find.text('Shoulders + Legs'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.expand_more_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Workout date'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Change workout focus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chest'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Apply focus'));
    await tester.tap(find.text('Apply focus'));
    await tester.pumpAndSettle();
    expect(find.text('Shoulders + Legs + Chest'), findsOneWidget);
    await tester.ensureVisible(find.text('Shoulder Press'));
    await tester.tap(find.text('Shoulder Press'));
    await tester.pumpAndSettle();
    expect(find.text('Edit exercise'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '12');
    await tester.ensureVisible(find.text('UPDATE EXERCISE'));
    await tester.tap(find.text('UPDATE EXERCISE'));
    await tester.pumpAndSettle();
    expect(find.textContaining('12.0 kg'), findsOneWidget);
  });

  testWidgets('Progress has one chart and offers health and meal metrics', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: fitTheme(),
        home: Scaffold(body: Progress(j)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Trend), findsOneWidget);
    await tester.tap(find.byTooltip('Choose a chart'));
    await tester.pumpAndSettle();
    expect(find.text('Body weight'), findsOneWidget);
    await tester.tap(find.text('Protein'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Show chart'));
    await tester.tap(find.text('Show chart'));
    await tester.pumpAndSettle();
    expect(find.text('Protein per day'), findsOneWidget);
  });

  testWidgets('sign up validates confirmation and returns to sign in', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: fitTheme(), home: const LoginScreen()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign up'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(2), 'secret123');
    await tester.enterText(fields.last, 'different');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
  });

  testWidgets('log half a scoop and omit retired foods from Recent only', (
    tester,
  ) async {
    final journal = MealJournal()..foods = j.foods;
    journal.log.add({
      ...food('Old food', '100 g', 'USDA', 90, 1, 14, 3),
      'day': journal.today,
      'planned': false,
      'qty': 1,
      'slot': 'Lunch',
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: fitTheme(),
        home: Scaffold(body: Meals(journal)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add food'));
    await tester.pumpAndSettle();
    expect(find.text('USDA'), findsNothing);
    expect(find.text('Camera'), findsNothing);
    await tester.tap(find.text('Basics'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'whey');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Whey protein'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '0.5');
    await tester.pumpAndSettle();
    expect(find.text('60 kcal'), findsOneWidget);
    await tester.ensureVisible(find.text('Log food'));
    await tester.tap(find.text('Log food'));
    await tester.pumpAndSettle();
    expect(journal.log.last['qty'], 0.5);
    expect(totals(journal.log)['protein'], 13);
    await tester.tap(find.text('Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recent'));
    await tester.pumpAndSettle();
    expect(find.text('Old food'), findsNothing);
    expect(find.text('Whey protein'), findsOneWidget);
  });

  testWidgets('select a dish, adjust servings and switch to plan', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: fitTheme(),
        home: Scaffold(body: Meals(j)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Indian'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'soya chaap');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soya chaap'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '2');
    await tester.pumpAndSettle();
    expect(find.text('432 kcal'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Save to meal plan'), findsOneWidget);
  });
}
