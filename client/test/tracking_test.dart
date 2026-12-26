import 'package:client/main/water.dart';
import 'dart:io';
import 'dart:ui' show PictureRecorder;
import 'package:client/v2/journal.dart';
import 'package:client/v2/learn.dart';
import 'package:client/v2/lessons.dart';
import 'package:client/v2/motion.dart';
import 'package:client/v2/photos.dart';
import 'package:client/v2/report.dart';
import 'package:client/v2/trends.dart';
import 'package:client/v2/training.dart';
import 'package:client/v2/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

RowData lift(String date, int kg, int reps) => {
  'workout_date': date,
  'workout_day': 'Legs',
  'exercises': [
    {
      'name': 'Squat',
      'sets': [
        {'weight': kg, 'reps': reps},
      ],
    },
  ],
};
RowData meal(String date, int kcal, {bool planned = false}) => {
  'day': date,
  'kcal': kcal,
  'qty': 2,
  'protein': 5,
  'carbs': 10,
  'fat': 2,
  'planned': planned,
};

class Fixture extends Journal {
  Fixture() : super('demo') {
    workouts = [
      lift('2026-11-05', 80, 5),
      lift('2026-12-01', 80, 6),
      lift('2027-01-01', 100, 1),
      {'workout_date': '2026-12-10', 'workout_day': 'Rest'},
    ];
    weights = [
      {'created_at': '2026-12-31T13:00', 'weight': 69},
      {'created_at': '2026-12-31T07:00', 'weight': 70},
    ];
    water = [
      {'logged_at': '2026-12-10', 'amount_ml': 250},
      {'logged_at': '2026-12-10', 'amount_ml': 150},
      {'logged_at': '2026-11-11', 'amount_ml': 500},
    ];
  }
  @override
  DateTime get now => DateTime(2027, 1, 15);
  @override
  Future<List> fetchWater() async => [
    for (final (i, e) in water.indexed)
      {...e, 'id': i, 'created_at': "${e['logged_at']}T12:00:00"},
  ];
  @override
  Iterable<RowData> rows(String kind) => kind == 'meal'
      ? [
          meal('2026-11-05', 600),
          meal('2026-12-01', 400),
          meal('2026-12-01', 300),
          meal('2026-12-02', 900, planned: true),
          meal('2027-01-01', 2000),
        ]
      : [];
}

void main() {
  testWidgets(
    'Water tracker keeps one editable row while its graph retains all drinks',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(theme: fitTheme(), home: WaterTrackerScreen(Fixture())),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Dismissible), findsOneWidget);
      expect(find.text('Latest entry'), findsOneWidget);
      expect(
        tester.widget<HealthTrend>(find.byType(HealthTrend)).entries,
        hasLength(3),
      );
    },
  );
  testWidgets('Search the library and filter by training group', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: fitTheme(), home: const ExerciseLibrary()),
    );
    await tester.enterText(find.byType(TextField), 'squat');
    await tester.pumpAndSettle();
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('Bodyweight squats'), findsOneWidget);
    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();
    expect(find.text('Squat'), findsNothing);
  });
  testWidgets('Current report link opens the prior month until the last day', (
    tester,
  ) async {
    final j = Fixture();
    await tester.pumpWidget(
      MaterialApp(
        theme: fitTheme(),
        home: Scaffold(body: ReportLink(j, j.now)),
      ),
    );
    expect(find.textContaining('Opens 31 Jan'), findsOneWidget);
    await tester.tap(find.text('Monthly report'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('1 exercise PRs'), findsOneWidget);
  });

  test(
    'Last local day unlocks reports and previous reports stay available',
    () {
      for (final last in [
        DateTime(2026, 2, 28),
        DateTime(2028, 2, 29),
        DateTime(2026, 4, 30),
        DateTime(2026, 12, 31),
      ]) {
        expect(
          reportReady(last, last.subtract(const Duration(seconds: 1))),
          isFalse,
        );
        expect(reportReady(last, last), isTrue);
        expect(reportReady(last, DateTime(2030)), isTrue);
      }
      expect(latestReport(DateTime(2027, 1, 1)), DateTime(2026, 12));
    },
  );
  test(
    'Report compares PRs with earlier months and excludes planned meals, later months and rest days',
    () {
      final j = Fixture();
      final r = MonthlyReport(j, DateTime(2026, 12));
      expect(r.prs['squat']!.reps, 6);
      expect(r.training.volume, 480);
      expect(r.training.sessions, 1);
      expect(r.water, {'2026-12-10': 400});
      expect(r.readings['Body weight'], [70, 69]);
      expect(r.macros['kcal'], 1400);
      expect(r.macros['protein'], 20);
      expect(r.calorieRecord, isTrue);
      j.workouts.add(lift('2025-12-01', 85, 2));
      expect(MonthlyReport(j, DateTime(2026, 12)).prs, isEmpty);
    },
  );
  test(
    'Only one photo file per month and account, with separate years',
    () async {
      final dir = await Directory.systemTemp.createTemp('fitflow_test_');
      addTearDown(() => dir.delete(recursive: true));
      final store = PhotoStore(dir, 'A');
      await store.save(DateTime(2026, 12, 4), Uint8List.fromList([1]));
      await store.save(DateTime(2026, 12, 31), Uint8List.fromList([2]));
      await store.save(DateTime(2025, 12), Uint8List.fromList([3]));
      expect(await store.months(), [DateTime(2026, 12), DateTime(2025, 12)]);
      expect(await store.file(DateTime(2026, 12)).readAsBytes(), [2]);
      expect(await PhotoStore(dir, 'a').months(), isEmpty);
    },
  );
  testWidgets('Two same-day weights can be inspected separately', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HealthTrend('Body weight', Fixture().weights)),
      ),
    );
    expect(find.text('69 kg'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous point'));
    await tester.pump();
    expect(find.text('70 kg'), findsOneWidget);
  });
  testWidgets('Water includes daily totals and each individual drink', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: HealthTrend('Water', Fixture().water))),
    );
    expect(find.text('400 ml'), findsOneWidget);
    await tester.tap(find.text('Each drink'));
    await tester.pumpAndSettle();
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);
  });
  testWidgets('Month report renders on a compact screen', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: fitTheme(),
        home: ReportPage(Fixture(), DateTime(2026, 12)),
      ),
    );
    await tester.scrollUntilVisible(find.text('Weight range'), 200);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Every built-in exercise has voice cues and a renderable motion',
    (tester) async {
      final names = {
        for (final group in [
          ...exerciseLibrary.values,
          ...homeExercises.values,
        ])
          ...group,
      }..remove('Rest Day Log');
      for (final name in names) {
        final lesson = lessonFor(name);
        expect(lesson, isNotNull, reason: name);
        expect(lesson!.action, isNotEmpty);
        expect(lesson.setup, isNotEmpty);
        expect(demoNames.containsKey(name.toLowerCase()), isTrue);
        for (final frame in [0.0, .25, .5, .75]) {
          final recorder = PictureRecorder();
          MotionPainter(
            lesson,
            AlwaysStoppedAnimation(frame),
          ).paint(Canvas(recorder), const Size(360, 266));
          recorder.endRecording().dispose();
        }
      }
    },
  );
  testWidgets(
    'Player speaks selected lesson, supports mute, pause, slow motion and replay',
    (tester) async {
      final calls = <MethodCall>[];
      const channel = MethodChannel('flutter_tts');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return 1;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(theme: fitTheme(), home: const DemoPlayer('Squat')),
      );
      await tester.pump();
      expect(
        calls.where((c) => c.method == 'speak').single.arguments.toString(),
        contains(lessonFor('Squat')!.action),
      );
      await tester.tap(find.byTooltip('Mute voice'));
      await tester.pump();
      expect(calls.last.method, 'stop');
      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      expect(find.byTooltip('Play'), findsOneWidget);
      await tester.tap(find.text('1×'));
      await tester.pump();
      expect(find.text('0.5×'), findsOneWidget);
      await tester.tap(find.byTooltip('Replay'));
      await tester.pump();
      expect(calls.where((c) => c.method == 'speak'), hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
