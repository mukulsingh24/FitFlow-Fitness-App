import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:client/v2/coach.dart';
import 'package:client/v2/journal.dart';
import 'package:client/v2/meals.dart';
import 'package:client/v2/language.dart';
import 'package:client/v2/progress.dart';
import 'package:client/v2/scan.dart';
import 'package:client/v2/today.dart';
import 'package:client/v2/ui.dart';
import 'package:client/main/main_navigation.dart';
import 'package:client/main/workout.dart';
import 'package:client/auth/login.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class Sample extends Journal {
  Sample() : super('fixture');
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
    expect(j.foods.length, greaterThanOrEqualTo(292));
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
  test('real model metadata and tokenizer', () async {
    final vocab = const LineSplitter().convert(
      await rootBundle.loadString('assets/vocab.txt'),
    );
    final ids = tokenize('Hello world', {
      for (final (i, t) in vocab.indexed) t: i,
    });
    expect(ids, [101, 7592, 2088, 102]);
    expect(
      const LineSplitter()
          .convert(await rootBundle.loadString('assets/labels.txt'))
          .length,
      2024,
    );
    expect(
      photoMatches(j.foods, ['White rice', 'Masala dosa']).first['name'],
      'Rice',
    );
    expect(topLabels([245, 2, 1], ['none', 'pizza', 'bread']), isEmpty);
  });
  test(
    'barcode parses Open Food Facts values and rejects incomplete products',
    () {
      expect(
        product({
          'product': {
            'product_name': 'Milk',
            'nutriments': {
              'energy-kcal_100g': 61,
              'proteins_100g': 3.5,
              'fat_100g': 3.4,
              'carbohydrates_100g': 4,
            },
          },
        })!['protein'],
        3.5,
      );
      expect(
        product({
          'product': {'product_name': 'Milk'},
        }),
        isNull,
      );
    },
  );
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
  for (final size in [const Size(390, 844), const Size(320, 640)]) {
    testWidgets('V2 screens at ${size.width}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      void go(int i) {}
      for (final (i, body) in <Widget>[
        Today(j, go),
        WorkoutScreen(history: const [], coach: () {}),
        Meals(j),
        Progress(j),
        Coach(j, go),
        const LoginScreen(),
        FoodFinder(j),
        WorkoutScreen(
          history: const [],
          workoutToEdit: workoutDraft(j, 'legs at home'),
        ),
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
            for (final f in ['train', 'veg']) {
              await precacheImage(
                AssetImage('assets/$f.jpg'),
                key.currentContext!,
              );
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
