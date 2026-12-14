import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:client/v2/language.dart';
import 'package:client/v2/scan.dart';
import 'package:client/v2/journal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('MobileNet and MiniLM inference run locally', (tester) async {
    final jpg = await rootBundle.load('assets/veg.jpg');
    final model = await rootBundle.load('assets/food.tflite');
    final labels = const LineSplitter().convert(
      await rootBundle.loadString('assets/labels.txt'),
    );
    final scores = classify((
      jpg.buffer.asUint8List(),
      model.buffer.asUint8List(),
    ));
    expect(scores.length, labels.length);
    final names = topLabels(scores, labels);
    debugPrint('Detected dishes $names');
    expect(names, isNotEmpty);
    expect(photoMatches(await loadFoods(), names), isNotEmpty);
    final language = Language();
    final expected = {
      'Plan a workout': 'train',
      'Shoulders and legs on the same day': 'train',
      'Suggest a meal': 'suggest',
      'Protein left?': 'nutrition',
      'Log 250 ml water': 'water',
      'Show my PRs': 'records',
      'Set goals': 'goals',
      'Build my next workout routine for the gym': 'train',
      'Can you help me decide what to eat for dinner?': 'suggest',
    };
    for (final route in expected.entries) {
      final intent = await language.intent(route.key);
      expect(language.loaded, isTrue);
      expect(intent, route.value, reason: route.key);
    }
    if (const bool.fromEnvironment('EXPORT_INTENTS')) {
      for (final e in language.prototypes.entries) {
        for (final v in e.value) {
          debugPrintSynchronously(
            'VECTOR ${e.key} ${base64Encode(Float32List.fromList(v).buffer.asUint8List())}',
          );
        }
      }
    }
  });
  testWidgets('Journal stays local without authentication and reopens', (
    tester,
  ) async {
    final j = Journal('integration-user');
    await j.init();
    await j.setReminderInterval(3);
    await j.write({
      'kind': 'measure',
      'metric': 'Waist',
      'cm': 84.5,
      'day': j.today,
    }, key: 'test');
    await j.write({
      ...j.foods.first,
      'day': j.today,
      'kind': 'meal',
      'slot': 'Lunch',
      'planned': false,
      'qty': 1.5,
    }, key: 'food');
    final other = Journal('another-test-user');
    await other.init();
    expect(other.meals(j.today), isEmpty);
    final copy = Journal('integration-user');
    int? restoredHours;
    await copy.init(
      restoreReminder: (hours) async {
        restoredHours = hours;
      },
    );
    expect(restoredHours, 3);
    await copy.setReminderInterval(null);
    expect(copy.rows('measure').single['cm'], 84.5);
    expect(totals(copy.meals(copy.today))['kcal'], 324);
    await copy.write(null, key: 'food');
    await copy.write(null, key: 'test');
    expect(copy.rows('measure'), isEmpty);
  });
}
