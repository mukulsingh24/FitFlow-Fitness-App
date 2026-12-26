import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

typedef RowData = Map<String, dynamic>;
String day(DateTime date) => date.toIso8601String().substring(0, 10);
String fmt(num n) => n.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
const slots = ['Breakfast', 'Lunch', 'Dinner', 'Snack'];
const metrics = ['Waist', 'Chest', 'Hips', 'Arm', 'Thigh', 'Neck'];
const nutrients = ['kcal', 'protein', 'carbs', 'fat'];
const defaults = <String, dynamic>{
  'kind': 'goals',
  'kcal': 2000,
  'protein': 100,
  'carbs': 250,
  'fat': 67,
  'sessions': 4,
  'diet': 'Any',
  'focus': 'Fitness',
};
RowData food(
  String name,
  String unit,
  String source,
  num kcal,
  num protein,
  num carbs,
  num fat,
) => {
  'name': name,
  'unit': unit,
  'source': source,
  'kcal': kcal,
  'protein': protein,
  'carbs': carbs,
  'fat': fat,
};
Future<List<RowData>> loadFoods() async {
  final data =
      jsonDecode(await rootBundle.loadString('assets/foods.json')) as List;
  return [for (final f in data) food(f[0], f[1], f[2], f[3], f[4], f[5], f[6])];
}

Map<String, double> totals(Iterable<RowData> meals) => {
  for (final k in nutrients)
    k: meals
        .where((e) => e['planned'] == false)
        .fold<double>(0, (v, e) => v + e[k] * e['qty']),
};

class Journal extends ChangeNotifier {
  Journal(this.uid);
  final String uid;
  late final _prefs = SharedPreferencesAsync();
  String get _key => 'fitflow_v2_$uid';
  Map<String, RowData> _entries = {};
  final _pending = <String>{};
  bool ready = false,
      busy = false,
      synced = false,
      offline = false,
      syncing = false,
      closed = false;
  List<RowData> foods = [];
  List workouts = [],
      weights = [],
      water = [],
      bmi = [],
      calories = [],
      alerts = [];
  String name = '';
  int? reminderInterval;
  DateTime get now => DateTime.now();
  String get today => day(now);
  RowData get goals =>
      _entries['goals']?['payload'] ??
      {
        ...defaults,
        if (calories.isNotEmpty && (calories.first['target_calories'] ?? 0) > 0)
          'kcal': calories.first['target_calories'].round(),
      };
  Iterable<RowData> rows(String kind) sync* {
    for (final e in _entries.values) {
      if (e['payload']?['kind'] == kind) {
        yield {...e['payload'] as RowData, 'key': e['key']};
      }
    }
  }

  List<RowData> meals(String date) =>
      rows('meal').where((e) => e['day'] == date).toList();
  Future<List> fetchWater() => ApiService.getWaterHistory();
  int get ml => water
      .where((e) => e['logged_at'] == today)
      .fold<int>(0, (v, e) => v + (e['amount_ml'] as int));
  Future<void> init({Future<void> Function(int?)? restoreReminder}) async {
    foods = await loadFoods();
    final cached = jsonDecode(await _prefs.getString(_key) ?? '{}');
    _entries = Map<String, RowData>.from(cached['entries'] ?? {});
    _pending.addAll(List<String>.from(cached['pending'] ?? []));
    final hours = await _prefs.getInt('${_key}_water_interval');
    if (hours != null && hours >= 1 && hours <= 24) reminderInterval = hours;
    if (!closed) await restoreReminder?.call(reminderInterval);
    ready = true;
    emit();
    await refresh();
  }

  void emit() {
    if (!closed) notifyListeners();
  }

  @override
  void dispose() {
    closed = true;
    super.dispose();
  }

  bool _again = false;
  Future<void> refresh() async {
    if (closed) return;
    if (busy) {
      _again = true;
      return;
    }
    busy = true;
    emit();
    try {
      final profile = await ApiService.getCurrentUser().timeout(
        const Duration(seconds: 65),
      );
      if (closed) return;
      name = (profile['name'] ?? '').toString().trim();
      offline = false;
      unawaited(sync());
      Future<void> fetch(
        Future<List> Function() get,
        void Function(List) assign,
      ) async {
        try {
          assign(await get().timeout(const Duration(seconds: 25)));
        } catch (_) {
          offline = true;
        }
        emit();
      }

      await Future.wait([
        fetch(
          ApiService.getWorkoutHistory,
          (v) => workouts = v
            ..sort((a, b) => b['workout_date'].compareTo(a['workout_date'])),
        ),
        fetch(fetchWater, (v) => water = v),
        fetch(ApiService.getCalorieHistory, (v) => calories = v),
        fetch(ApiService.getBMIHistory, (v) => bmi = v),
        fetch(ApiService.getWeightHistory, (v) => weights = v),
        fetch(ApiService.getNotifications, (v) => alerts = v),
      ]);
    } catch (_) {
      offline = true;
    } finally {
      busy = false;
      emit();
      if (_again) {
        _again = false;
        unawaited(refresh());
      }
    }
  }

  Future<void> _save() => _prefs.setString(
    _key,
    jsonEncode({'entries': _entries, 'pending': _pending.toList()}),
  );
  Future<void> write(RowData? data, {String? key}) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    key ??= '${stamp}_${Random.secure().nextInt(1 << 31)}';
    final old = _entries[key];
    final wasPending = _pending.contains(key);
    _entries[key] = {
      'key': key,
      'revision': max<int>(stamp, (old?['revision'] ?? 0) + 1),
      'payload': data,
    };
    _pending.add(key);
    try {
      await _save();
    } catch (_) {
      if (old == null) {
        _entries.remove(key);
      } else {
        _entries[key] = old;
      }
      if (!wasPending) _pending.remove(key);
      rethrow;
    }
    emit();
    unawaited(sync());
  }

  Future<void> sync() async {
    if (syncing || closed || !ready) return;
    syncing = true;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || uid != user.uid) return;
      final token = await user.getIdToken();
      do {
        final batch = _pending.take(200).map((k) => _entries[k]!).toList();
        final res = await http
            .post(
              Uri.parse('${ApiService.baseUrl}/v2/sync'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode(batch),
            )
            .timeout(const Duration(seconds: 30));
        if (res.statusCode != 200) throw Exception('Sync unavailable');
        if (closed) return;
        final remote = jsonDecode(utf8.decode(res.bodyBytes)) as List;
        for (final change in batch) {
          if (_entries[change['key']] == change) _pending.remove(change['key']);
        }
        for (final row in remote) {
          final key = row['key'];
          if (!_pending.contains(key) &&
              row['revision'] >= (_entries[key]?['revision'] ?? 0)) {
            _entries[key] = row;
          }
        }
        await _save();
        synced = true;
      } while (_pending.isNotEmpty && !closed);
    } catch (_) {
      synced = false;
    } finally {
      syncing = false;
      emit();
    }
  }

  Future<void> setReminderInterval(int? hour) async {
    if (hour != null) RangeError.checkValueInInterval(hour, 1, 24);
    final k = '${_key}_water_interval';
    if (hour == null) {
      await _prefs.remove(k);
    } else {
      await _prefs.setInt(k, hour);
    }
    reminderInterval = hour;
    emit();
  }
}

int compareMeasurements(RowData a, RowData b) {
  final byDay = (b['day'] as String).compareTo(a['day']);
  return byDay != 0
      ? byDay
      : (b['key'] ?? '').toString().compareTo((a['key'] ?? '').toString());
}
