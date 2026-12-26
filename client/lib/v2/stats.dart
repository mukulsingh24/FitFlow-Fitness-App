import 'dart:math';

class Record {
  final String name, date;
  final double kg;
  final int reps;
  Record(this.name, this.date, this.kg, this.reps);
}

class Stats {
  final Map<String, Record> records = {};
  final Map<String, double> series = {};
  int sessions = 0, sets = 0, reps = 0;
  double volume = 0;
  Stats(List workouts, String month, String metric, {String? exercise}) {
    for (final w in workouts) {
      final String date = w['workout_date'];
      if (w['workout_day'] == 'Rest') continue;
      final inMonth = date.startsWith(month);
      if (inMonth) sessions++;
      for (final e in w['exercises']) {
        final String name = e['name'].trim();
        final key = name.toLowerCase();
        for (final s in e['sets']) {
          final double kg = (s['weight'] ?? 0).toDouble();
          final int count = s['reps'];
          final old = records[key];
          if (old == null ||
              kg > old.kg ||
              (kg == old.kg && count > old.reps)) {
            records[key] = Record(name, date, kg, count);
          }
          if (!inMonth) continue;
          volume += kg * count;
          sets++;
          reps += count;
          if (exercise != null && key != exercise) continue;
          if (metric == 'Best load') {
            series[date] = max(series[date] ?? 0, kg);
          } else if (metric == 'Volume' || metric == 'Reps') {
            series[date] =
                (series[date] ?? 0) + (metric == 'Volume' ? kg * count : count);
          }
        }
      }
    }
  }
}
