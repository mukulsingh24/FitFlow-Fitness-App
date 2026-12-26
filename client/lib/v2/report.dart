import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'journal.dart';
import 'stats.dart';
import 'trends.dart';
import 'ui.dart';

DateTime reportDate(DateTime month) => DateTime(month.year, month.month + 1, 0);
bool reportReady(DateTime month, DateTime now) =>
    !now.isBefore(reportDate(month));
DateTime latestReport(DateTime now) =>
    DateTime(now.year, now.month - (reportReady(now, now) ? 0 : 1));

class MonthlyReport {
  final String prefix;
  final Map<String, Record> prs = {};
  final Map<String, double> intake = {};
  final Map<String, List<double>> readings = {};
  final Set<String> activeDays = {};
  late final Stats training;
  late final Map<String, double> water, macros;
  double? previousCalorieBest;
  int mealCount = 0;
  MonthlyReport(Journal j, DateTime month)
    : prefix = day(month).substring(0, 7) {
    final before = <dynamic>[], current = <dynamic>[];
    for (final w in j.workouts) {
      final String date = w['workout_date'];
      if (date.compareTo(j.today) > 0 || w['workout_day'] == 'Rest') continue;
      if (date.startsWith(prefix)) {
        current.add(w);
        activeDays.add(date);
      } else if (date.compareTo(prefix) < 0) {
        before.add(w);
      }
    }
    current.sort((a, b) => a['workout_date'].compareTo(b['workout_date']));
    training = Stats(current, prefix, 'Volume');
    final previous = Stats(before, prefix, '').records;
    for (final e in training.records.entries) {
      final old = previous[e.key], best = e.value;
      if (old == null ||
          best.kg > old.kg ||
          (best.kg == old.kg && best.reps > old.reps)) {
        prs[e.key] = best;
      }
    }
    final meals = <RowData>[];
    final earlier = <String, double>{};
    for (final meal in j.rows('meal')) {
      final String date = meal['day'];
      if (meal['planned'] != false || date.compareTo(j.today) > 0) continue;
      if (date.startsWith(prefix)) {
        meals.add(meal);
      } else if (date.compareTo(prefix) >= 0) {
        continue;
      }
      final daily = date.startsWith(prefix) ? intake : earlier;
      daily[date] = (daily[date] ?? 0) + meal['kcal'] * meal['qty'];
    }
    mealCount = meals.length;
    macros = totals(meals);
    if (earlier.isNotEmpty) previousCalorieBest = earlier.values.reduce(max);
    bool matches(dynamic e) =>
        entryDate(e).startsWith(prefix) && entryDate(e).compareTo(j.today) <= 0;
    water = dailyWater(j.water.where(matches));
    final measures = j.rows('measure').where(matches).toList()
      ..sort(compareMeasurements);
    for (final (name, rows, key) in [
      ('Body weight', j.weights, 'weight'),
      ('BMI', j.bmi, 'bmi'),
      ('Calorie target', j.calories, 'target_calories'),
      for (final name in metrics)
        (name, measures.where((e) => e['metric'] == name).toList(), 'cm'),
    ]) {
      final values = [
        for (final e in rows.reversed.where(matches))
          (e[key] as num).toDouble(),
      ];
      if (values.isNotEmpty) readings[name] = values;
    }
  }
  MapEntry<String, double>? get peak => intake.isEmpty
      ? null
      : intake.entries.reduce((a, b) => a.value > b.value ? a : b);
  bool get calorieRecord =>
      peak != null &&
      (previousCalorieBest == null || peak!.value > previousCalorieBest!);
}

class ReportLink extends StatelessWidget {
  final Journal j;
  final DateTime month;
  const ReportLink(this.j, this.month, {super.key});
  @override
  Widget build(BuildContext context) {
    final ready = reportReady(month, j.now);
    final target = ready ? month : latestReport(j.now);
    final label = DateFormat('MMMM yyyy').format(target);
    return rowLink(
      Icons.description_outlined,
      'Monthly report',
      ready
          ? 'View $label'
          : 'Opens ${DateFormat('d MMM').format(reportDate(month))} · View $label',
      () => open(context, ReportPage(j, target)),
      color: lime,
    );
  }
}

class ReportPage extends StatelessWidget {
  final Journal j;
  final DateTime month;
  const ReportPage(this.j, this.month, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Monthly report')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: j,
        builder: (context, _) {
          if (!reportReady(month, j.now)) {
            return Center(
              child: note('Available on the last day of the month.'),
            );
          }
          final report = MonthlyReport(j, month);
          final stats = report.training;
          final peak = report.peak;
          final water = report.water.values.fold<double>(
            0,
            (sum, v) => sum + v,
          );
          final lifts = stats.records.values.toList()
            ..sort((a, b) => b.kg.compareTo(a.kg));
          Widget pair(String title, String value) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(child: note(title)),
                gap(8),
                Flexible(
                  child: Text(value, style: type(15), textAlign: TextAlign.end),
                ),
              ],
            ),
          );
          String short(String date) =>
              DateFormat('d MMM').format(DateTime.parse(date));
          return page([
            panel([
              label('FitFlow · Monthly report', lime),
              gap(4),
              Text(
                DateFormat('MMMM yyyy').format(month),
                style: type(29, Colors.white),
              ),
              gap(12),
              Text(
                '${stats.sessions} workouts  ·  ${report.activeDays.length} active days',
                style: type(15, Colors.white),
              ),
              gap(4),
              Text('${report.prs.length} exercise PRs', style: type(20, lime)),
            ], color: ink),
            if (j.offline || !j.synced || j.busy) ...[
              gap(),
              note(
                j.busy
                    ? 'Refreshing data…'
                    : 'Some logs may be missing. Pull down to refresh.',
              ),
            ],
            gap(),
            panel([
              heading('Training'),
              gap(8),
              pair('Sets / reps', '${stats.sets} / ${stats.reps}'),
              pair('Total volume', '${fmt(stats.volume)} kg'),
              if (lifts.isNotEmpty)
                pair(
                  'Heaviest set',
                  '${lifts.first.name} · ${fmt(lifts.first.kg)} kg × ${lifts.first.reps}',
                ),
              const Divider(),
              label('Best sets this month'),
              gap(6),
              if (lifts.isEmpty) note('No workouts logged.'),
              for (final lift in lifts)
                pair(
                  '${lift.name} · ${short(lift.date)}',
                  '${lift.kg > 0 ? '${fmt(lift.kg)} kg × ' : ''}${lift.reps} reps${report.prs.containsKey(lift.name.toLowerCase()) ? ' · PR' : ''}',
                ),
              if (lifts.isNotEmpty)
                note(
                  'PR marks a first recorded best, a heavier set or more reps at the same best load.',
                ),
            ]),
            gap(),
            panel([
              heading('Nutrition'),
              gap(6),
              if (peak == null)
                note('No meals marked eaten.')
              else ...[
                pair(
                  'Meals / days logged',
                  '${report.mealCount} / ${report.intake.length}',
                ),
                pair('Calories eaten', '${fmt(report.macros['kcal']!)} kcal'),
                pair(
                  'Average per logged day',
                  '${fmt(report.macros['kcal']! / report.intake.length)} kcal',
                ),
                pair(
                  'Highest day · ${short(peak.key)}',
                  '${fmt(peak.value)} kcal${report.calorieRecord ? ' · PR' : ''}',
                ),
                for (final k in ['protein', 'carbs', 'fat'])
                  pair(
                    '${k[0].toUpperCase()}${k.substring(1)}',
                    '${fmt(report.macros[k]!)} g',
                  ),
              ],
            ]),
            gap(),
            panel([
              heading('Water'),
              gap(6),
              if (report.water.isEmpty)
                note('No water logged.')
              else ...[
                pair(
                  'Total · ${report.water.length} days',
                  '${fmt(water / 1000)} L',
                ),
                pair(
                  'Average per logged day',
                  '${(water / report.water.length).round()} ml',
                ),
                pair(
                  'Highest day',
                  '${fmt(report.water.values.reduce(max))} ml',
                ),
              ],
            ]),
            gap(),
            panel([
              heading('Body & targets'),
              gap(6),
              if (report.readings.isEmpty)
                note('No measurements or calculations logged.')
              else ...[
                note('First and last entries this month'),
                for (final e in report.readings.entries)
                  pair(
                    e.key,
                    '${e.value.length > 1 ? '${fmt(e.value.first)} → ' : ''}${fmt(e.value.last)} ${healthMetrics[e.key]?.$2 ?? 'cm'}',
                  ),
                if (report.readings['Body weight'] case final values?) ...[
                  pair(
                    'Weight range',
                    '${fmt(values.reduce(min))} – ${fmt(values.reduce(max))} kg',
                  ),
                  if (values.length > 1)
                    pair('Change', '${fmt(values.last - values.first)} kg'),
                ],
              ],
            ]),
          ], refresh: j.refresh);
        },
      ),
    ),
  );
}
