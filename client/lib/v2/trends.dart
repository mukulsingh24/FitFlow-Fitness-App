import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'journal.dart';
import 'ui.dart';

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

const healthMetrics = {
  'Body weight': ('weight', 'kg'),
  'BMI': ('bmi', ''),
  'Water': ('amount_ml', 'ml'),
  'Calorie target': ('target_calories', 'kcal'),
};

String entryDate(Map entry) =>
    (entry['day'] ?? entry['logged_at'] ?? entry['created_at'])
        .toString()
        .substring(0, 10);

Map<String, double> dailyWater(Iterable entries) {
  final result = <String, double>{};
  for (final e in entries) {
    final date = entryDate(e);
    result[date] = (result[date] ?? 0) + (e['amount_ml'] as num);
  }
  return result;
}

class HealthTrend extends StatefulWidget {
  final String metric;
  final List entries;
  final bool embedded;
  const HealthTrend(
    this.metric,
    this.entries, {
    super.key,
    this.embedded = false,
  });
  @override
  State<HealthTrend> createState() => _HealthTrendState();
}

class _HealthTrendState extends State<HealthTrend> {
  int? selected;
  bool daily = true;
  @override
  void didUpdateWidget(HealthTrend oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entries.length != widget.entries.length ||
        oldWidget.metric != widget.metric) {
      selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final metric = widget.metric;
    final water = metric == 'Water';
    final (field, unit) = healthMetrics[metric] ?? ('cm', 'cm');
    // Tracker rows arrive newest first. Preserve separate readings, even at the same timestamp.
    final points = water && daily
        ? dailyWater(
            widget.entries,
          ).entries.map((e) => (e.key, e.value)).toList()
        : [
            for (final e in widget.entries.reversed)
              (
                (e['created_at'] ?? entryDate(e)).toString(),
                (e[field] as num).toDouble(),
              ),
          ];
    if (water && daily) points.sort((a, b) => a.$1.compareTo(b.$1));
    if (points.isEmpty) {
      return note(
        widget.embedded
            ? 'No entries this month.'
            : 'Log an entry to start your graph.',
      );
    }
    final n = points.length;
    final i = (selected ?? n - 1).clamp(0, n - 1);
    final (stamp, value) = points[i];
    String date(String s) => DateFormat('d MMM yy').format(DateTime.parse(s));
    final when = DateTime.parse(stamp);
    final data = {for (final (index, p) in points.indexed) index + 1: p.$2};
    final content = <Widget>[
      if (!widget.embedded) ...[
        heading('$metric trend', size: 18),
        gap(4),
        note('All time · Oldest to newest'),
      ],
      if (water)
        choices(
          ['Daily total', 'Each drink'],
          daily ? 'Daily total' : 'Each drink',
          (v) => setState(() {
            daily = v == 'Daily total';
            selected = null;
          }),
        ),
      gap(12),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label(
                  DateFormat(
                    stamp.contains('T') ? 'd MMM yyyy · HH:mm' : 'd MMM yyyy',
                  ).format(when),
                ),
                Text('${fmt(value)} $unit', style: type(26)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Previous point',
            onPressed: i > 0 ? () => setState(() => selected = i - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Next point',
            onPressed: i < n - 1
                ? () => setState(() => selected = i + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      gap(),
      LayoutBuilder(
        builder: (c, box) {
          void pick(Offset p) => setState(
            () => selected = ((p.dx - 6) / (box.maxWidth - 12) * (n - 1))
                .round()
                .clamp(0, n - 1),
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => pick(d.localPosition),
            onHorizontalDragUpdate: (d) => pick(d.localPosition),
            child: CustomPaint(
              size: Size(box.maxWidth, 126),
              painter: _Plot(data, i + 1, max(2, n)),
            ),
          );
        },
      ),
      gap(8),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          note(date(points.first.$1)),
          label('${i + 1} / $n'),
          if (n > 1) note(date(points.last.$1)),
        ],
      ),
    ];
    return widget.embedded
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: content,
          )
        : panel(content);
  }
}
