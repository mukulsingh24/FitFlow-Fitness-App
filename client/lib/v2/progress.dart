import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'journal.dart';
import 'ui.dart';

double oneRepMax(num kg, int reps) =>
    reps == 1 ? kg.toDouble() : kg * (1 + reps / 30);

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

class Trend extends StatefulWidget {
  final Map<String, double> data;
  final String unit;
  final int days;
  const Trend(this.data, this.unit, this.days, {super.key});
  @override
  State<Trend> createState() => _TrendState();
}

class _TrendState extends State<Trend> {
  int? selected;
  @override
  Widget build(BuildContext context) {
    final points = {
      for (final e in widget.data.entries)
        int.parse(e.key.substring(8, 10)): e.value,
    };
    if (points.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: note('No entries this month. Log a value to see the trend.'),
      );
    }
    final sorted = points.keys.toList()..sort();
    final current = points.containsKey(selected) ? selected! : sorted.last;
    final change = points[current]! - points[sorted.first]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label('Day $current'),
        gap(3),
        Row(
          children: [
            Expanded(
              child: Text(
                '${fmt(points[current]!)} ${widget.unit}',
                style: type(26),
              ),
            ),
            if (change != 0)
              Flexible(
                child: note(
                  '${change > 0 ? '+' : ''}${fmt(change)} since day ${sorted.first}',
                ),
              ),
          ],
        ),
        gap(14),
        LayoutBuilder(
          builder: (c, box) {
            void pick(Offset p) {
              final x =
                  (p.dx - 6) / (box.maxWidth - 12) * (widget.days - 1) + 1;
              setState(
                () => selected = sorted.reduce(
                  (a, b) => (a - x).abs() < (b - x).abs() ? a : b,
                ),
              );
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => pick(d.localPosition),
              onHorizontalDragUpdate: (d) => pick(d.localPosition),
              child: CustomPaint(
                size: Size(box.maxWidth, 130),
                painter: _Plot(points, current, widget.days),
              ),
            );
          },
        ),
        gap(6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final d in [1, 8, 15, 22, widget.days]) note('$d'),
          ],
        ),
        gap(6),
        if (points.length > 1) note('Tap a point to see that day.'),
      ],
    );
  }
}

class _Plot extends CustomPainter {
  final Map<int, double> points;
  final int current, days;
  _Plot(this.points, this.current, this.days);
  @override
  void paint(Canvas c, Size s) {
    final sorted = points.keys.toList()..sort();
    final low = points.values.reduce(min), high = points.values.reduce(max);
    Offset pos(int d) => Offset(
      6 + (d - 1) / (days - 1) * (s.width - 12),
      high == low
          ? s.height / 2
          : 8 + (high - points[d]!) / (high - low) * (s.height - 16),
    );
    for (int i = 0; i <= 4; i++) {
      final y = s.height * i / 4;
      c.drawLine(Offset(0, y), Offset(s.width, y), Paint()..color = line);
    }
    final path = Path()..addPolygon(sorted.map(pos).toList(), false);
    final area = Path.from(path)
      ..lineTo(pos(sorted.last).dx, s.height)
      ..lineTo(pos(sorted.first).dx, s.height)
      ..close();
    c.drawPath(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x750b9368), Color(0x030b9368)],
        ).createShader(Offset.zero & s),
    );
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..color = green
        ..strokeWidth = 3,
    );
    for (final d in sorted) {
      c.drawCircle(pos(d), d == current ? 6 : 3, Paint()..color = green);
    }
    c.drawCircle(pos(current), 3.5, Paint()..color = lime);
  }

  @override
  bool shouldRepaint(_Plot old) => true;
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
          ..sort((a, b) => b['day'].compareTo(a['day']));
    final data = stats.series;
    var unit = 'kg';
    if (metric == 'Reps') unit = 'reps';
    if (metrics.contains(metric)) {
      unit = 'cm';
      for (final e in measures.where((e) => e['metric'] == metric)) {
        data.putIfAbsent(e['day'], () => e['cm'].toDouble());
      }
    } else if (['Calories', 'Protein'].contains(metric)) {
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
        Trend(
          data,
          unit,
          DateTime(month.year, month.month + 1, 0).day,
          key: ValueKey('$prefix$metric$exercise'),
        ),
      ]),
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
          children: [
            for (final e in measures)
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
