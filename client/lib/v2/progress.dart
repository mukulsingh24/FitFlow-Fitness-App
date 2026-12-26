import 'stats.dart';
import 'trends.dart';
import 'report.dart';
import 'photos.dart';
export 'stats.dart';
export 'trends.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'journal.dart';
import 'ui.dart';

double oneRepMax(num kg, int reps) =>
    reps == 1 ? kg.toDouble() : kg * (1 + reps / 30);

Future<void> calculator(BuildContext context, {Record? record}) async {
  var load = record == null ? '' : fmt(record.kg),
      reps = record?.reps.toString() ?? '';
  await sheet<void>(context, 'One-rep max', (c, set) {
    final weight = parse(load, max: 1000), count = int.tryParse(reps);
    final value = weight != null && count != null && count > 0 && count <= 10
        ? oneRepMax(weight, count)
        : null;
    return [
      note(
        'Epley estimate for a loaded set of 1–10 reps. Use this as a reference, not a lifting target.',
      ),
      gap(),
      Row(
        children: [
          Expanded(
            child: number('Load (kg)', load, (v) => set(() => load = v)),
          ),
          gap(8),
          Expanded(child: number('Reps', reps, (v) => set(() => reps = v))),
        ],
      ),
      gap(),
      panel([
        label('Estimated 1RM', lime),
        Text(
          value == null ? '— kg' : '${fmt(value)} kg',
          style: type(38, Colors.white),
        ),
        if (value != null) ...[
          gap(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final p in [60, 75, 90])
                Text(
                  '$p%\n${fmt(value * p / 100)} kg',
                  style: type(13, Colors.white),
                ),
            ],
          ),
        ],
      ], color: ink),
    ];
  });
}

Future<void> measure(BuildContext context, Journal j, {RowData? old}) async {
  String metric = old?['metric'] ?? 'Waist',
      cm = old == null ? '' : fmt(old['cm']);
  DateTime date = old == null ? j.now : DateTime.parse(old['day']);
  await sheet<void>(
    context,
    'Body measurement',
    (c, set) => [
      choices(metrics, metric, (v) => set(() => metric = v)),
      gap(),
      number('Centimetres', cm, (v) => set(() => cm = v)),
      dateSwitch(c, date, (d) => set(() => date = d)),
      if (day(date).compareTo(j.today) > 0)
        note('Choose today or an earlier date.'),
      actionButton(
        'Save measurement',
        Icons.check,
        parse(cm) == null || day(date).compareTo(j.today) > 0
            ? null
            : () async {
                await j.write({
                  'kind': 'measure',
                  'day': day(date),
                  'metric': metric,
                  'cm': parse(cm),
                }, key: old?['key']);
                if (c.mounted) Navigator.pop(c);
              },
      ),
    ],
  );
}

class Progress extends StatefulWidget {
  final Journal j;
  const Progress(this.j, {super.key});
  @override
  State<Progress> createState() => _ProgressState();
}

class _ProgressState extends State<Progress> {
  late DateTime month = DateTime(widget.j.now.year, widget.j.now.month);
  String metric = 'Reps';
  String? exercise;
  @override
  Widget build(BuildContext context) {
    final j = widget.j;
    final prefix = day(month).substring(0, 7);
    final workouts = j.workouts
        .where((w) => w['workout_date'].compareTo(j.today) <= 0)
        .toList();
    final stats = Stats(workouts, prefix, metric, exercise: exercise);
    final measures =
        j.rows('measure').where((e) => e['day'].startsWith(prefix)).toList()
          ..sort(compareMeasurements);
    final data = stats.series;
    var unit = 'kg';
    if (metric == 'Reps') unit = 'reps';
    final readings = switch (metric) {
      'Body weight' => j.weights,
      'Water' => j.water,
      'BMI' => j.bmi,
      'Calorie target' => j.calories,
      _ => null,
    };
    if (['Calories', 'Protein'].contains(metric)) {
      unit = metric == 'Calories' ? 'kcal' : 'g';
      for (final e
          in j
              .rows('meal')
              .where((e) => e['day'].startsWith(prefix) && !e['planned'])) {
        data[e['day']] =
            (data[e['day']] ?? 0) +
            e[metric == 'Calories' ? 'kcal' : 'protein'] * e['qty'];
      }
    }
    final records = stats.records.entries.toList()
      ..sort((a, b) => b.value.date.compareTo(a.value.date));
    const training = ['Reps', 'Volume', 'Best load'];
    final filtered = training.contains(metric) ? stats.records[exercise] : null;
    Future<void> changeChart() async {
      var choice = metric;
      String? lift = filtered == null ? null : exercise;
      await sheet<void>(
        context,
        'Choose a chart',
        (c, set) => [
          for (final (title, options) in [
            ('Training', training),
            ('Meals', ['Calories', 'Protein']),
            ('Health', healthMetrics.keys.toList()),
            ('Measurements', metrics),
          ]) ...[
            label(title),
            gap(6),
            choices(options, choice, (v) => set(() => choice = v)),
            gap(12),
          ],
          if (training.contains(choice) && records.isNotEmpty) ...[
            DropdownButton<String>(
              isExpanded: true,
              value: lift ?? '',
              items: [
                const DropdownMenuItem(value: '', child: Text('All exercises')),
                for (final r in records)
                  DropdownMenuItem(
                    value: r.key,
                    child: Text(r.value.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => set(() => lift = v == '' ? null : v),
            ),
            gap(),
          ],
          actionButton('Show chart', Icons.check, () {
            setState(() {
              metric = choice;
              exercise = training.contains(choice) ? lift : null;
            });
            Navigator.pop(c);
          }),
        ],
      );
    }

    return page([
      heading('Progress', size: 32),
      dateSwitch(context, month, (m) => setState(() => month = m), month: true),
      gap(6),
      panel(
        [
          Row(
            children: [
              for (final (value, title) in [
                (stats.sessions, 'Workouts'),
                (stats.sets, 'Sets'),
                (stats.reps, 'Reps'),
              ])
                Expanded(
                  child: Column(
                    children: [
                      FittedBox(
                        child: Text(
                          NumberFormat.decimalPattern().format(value),
                          style: type(29, lime, FontWeight.w800),
                        ),
                      ),
                      gap(4),
                      note(title, color: Colors.white),
                    ],
                  ),
                ),
            ],
          ),
        ],
        color: ink,
        padding: 20,
      ),
      gap(),
      panel([
        heading(
          switch (metric) {
            'Volume' => 'Training volume',
            _ when readings != null => '$metric trend',
            'Best load' => 'Heaviest lift',
            _ =>
              metrics.contains(metric)
                  ? '$metric measurement'
                  : '$metric per day',
          },
          size: 18,
          action: IconButton(
            tooltip: 'Choose a chart',
            onPressed: changeChart,
            icon: const Icon(Icons.tune_rounded, color: green),
          ),
        ),
        if (filtered != null) note(filtered.name),
        if (metric == 'Volume' && filtered == null)
          note('${fmt(stats.volume)} kg total this month'),
        gap(8),
        if (readings != null || metrics.contains(metric))
          HealthTrend(
            metric,
            readings?.where((e) => entryDate(e).startsWith(prefix)).toList() ??
                measures.where((e) => e['metric'] == metric).toList(),
            embedded: true,
            key: ValueKey('$prefix$metric'),
          )
        else
          Trend(
            data,
            unit,
            DateTime(month.year, month.month + 1, 0).day,
            key: ValueKey('$prefix$metric$exercise'),
          ),
      ]),
      gap(),
      panel([
        ReportLink(j, month),
        const Divider(height: 1),
        rowLink(
          Icons.photo_camera_outlined,
          'Progress photos',
          'One photo per month',
          () => open(context, ProgressPhotos(j.uid, month)),
          color: sky,
        ),
      ], padding: 10),
      gap(),
      panel([
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 6),
          shape: const Border(),
          leading: orb(Icons.emoji_events_outlined, color: lime),
          title: Text('Personal records', style: type(15)),
          children: [
            if (records.isEmpty)
              note('Complete a workout to see your best lifts.'),
            for (final r in records)
              rowLink(
                Icons.fitness_center,
                r.value.name,
                '${r.value.date} · ${r.value.reps} reps',
                () => calculator(context, record: r.value),
                end: Text('${fmt(r.value.kg)} kg', style: type(14)),
              ),
            TextButton.icon(
              onPressed: () => calculator(context),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('One-rep max calculator'),
            ),
          ],
        ),
        const Divider(color: line, height: 1),
        ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 6),
          shape: const Border(),
          leading: orb(Icons.straighten_rounded, color: lilac),
          title: Text('Measurements', style: type(15)),
          subtitle: note('Latest per measurement this month'),
          children: [
            for (final name in metrics)
              for (final e
                  in measures.where((e) => e['metric'] == name).take(1))
                rowLink(
                  Icons.straighten,
                  '${e['metric']} · ${fmt(e['cm'])} cm',
                  e['day'],
                  () => measure(context, j, old: e),
                  end: IconButton(
                    tooltip: 'Remove measurement',
                    onPressed: () => removeEntry(context, j, e),
                    icon: const Icon(Icons.close),
                  ),
                ),
            TextButton.icon(
              onPressed: () => measure(context, j),
              icon: const Icon(Icons.add),
              label: const Text('Add measurement'),
            ),
          ],
        ),
      ], padding: 10),
    ], refresh: j.refresh);
  }
}
