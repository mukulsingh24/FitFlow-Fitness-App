import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main/notifications.dart';
import '../main/profile.dart';
import '../main/health.dart';
import '../main/water.dart';
import '../main/weight.dart';
import '../main/bmi.dart';
import '../main/calorie.dart';
import 'meals.dart';
import 'hydration.dart';
import 'journal.dart';
import 'ui.dart';

class Today extends StatelessWidget {
  final Journal j;
  final ValueChanged<int> go;
  const Today(this.j, this.go, {super.key});
  @override
  Widget build(BuildContext context) {
    final now = j.now;
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final sessions = {
      for (final w in j.workouts)
        if (w['workout_day'] != 'Rest' &&
            w['workout_date'].compareTo(j.today) <= 0)
          w['workout_date'] as String,
    };
    final week = sessions.where((e) => e.compareTo(day(monday)) >= 0).length;
    final meals = j.meals(j.today);
    final intake = totals(meals);
    final goals = j.goals;
    final unread = j.alerts.where((e) => e['is_read'] == false).length;
    final planned = meals.where((e) => e['planned']).length;
    final activities = <({String date, String text, IconData icon})>[
      for (final w in j.workouts.take(3))
        (
          date: w['created_at'],
          text: "${w['workout_day']} workout",
          icon: Icons.fitness_center,
        ),
      for (final e in j.bmi.take(3))
        (
          date: e['created_at'],
          text: 'BMI • ${fmt(e['bmi'])}',
          icon: Icons.monitor_heart_outlined,
        ),
      for (final e in j.calories.take(3))
        (
          date: e['created_at'],
          text: 'Calorie target • ${e['target_calories'].round()} kcal',
          icon: Icons.bolt,
        ),
      for (final e in j.weights.take(3))
        (
          date: e['created_at'],
          text: 'Weight • ${fmt(e['weight'])} kg',
          icon: Icons.monitor_weight_outlined,
        ),
      for (final e in j.water.take(3))
        (
          date: e['created_at'],
          text: 'Water • ${e['amount_ml']} ml',
          icon: Icons.water_drop_outlined,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));
    Future<void> visit(Widget screen) async {
      await open(context, screen);
      await j.refresh();
    }

    final first = j.name.split(' ').first;
    final hello = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    return page([
      Row(
        children: [
          brand(),
          const Spacer(),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => visit(const NotificationsScreen()),
            icon: Badge.count(
              count: unread,
              isLabelVisible: unread > 0,
              child: const Icon(Icons.notifications_none_rounded, size: 26),
            ),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => visit(const ProfileScreen()),
            icon: CircleAvatar(
              radius: 19,
              backgroundColor: haze,
              child: first.isEmpty
                  ? const Icon(Icons.person_outline, color: ink)
                  : Text(first.characters.first.toUpperCase(), style: type(16)),
            ),
          ),
        ],
      ),
      gap(16),
      label(DateFormat('EEEE, d MMMM').format(now)),
      gap(4),
      Text(
        first.isEmpty ? hello : '$hello, $first',
        style: type(29, ink, FontWeight.w800),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      gap(18),
      if (j.offline) ...[
        TextButton.icon(
          onPressed: j.refresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Some history is unavailable. Retry'),
        ),
        gap(6),
      ],
      panel(
        [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Daily goals', style: type(20, Colors.white)),
              IconButton(
                tooltip: 'Edit targets',
                visualDensity: VisualDensity.compact,
                onPressed: () => goalsSheet(context, j),
                icon: const Icon(
                  Icons.tune_rounded,
                  color: Colors.white70,
                  size: 21,
                ),
              ),
            ],
          ),
          gap(14),
          Row(
            children: [
              Expanded(
                flex: 9,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: CustomPaint(
                    painter: _Rings([
                      intake['kcal']! / goals['kcal'],
                      intake['protein']! / goals['protein'],
                      j.ml / 3000,
                    ]),
                    child: Center(
                      child: Icon(
                        Icons.bolt_rounded,
                        color: lime,
                        size: MediaQuery.sizeOf(context).width < 355 ? 22 : 34,
                      ),
                    ),
                  ),
                ),
              ),
              gap(20),
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, a) in [
                      (
                        'Calories',
                        intake['kcal']!.round(),
                        '${goals['kcal']} kcal',
                      ),
                      (
                        'Protein',
                        intake['protein']!.round(),
                        '${goals['protein']} g',
                      ),
                      ('Water', j.ml, '3000 ml'),
                    ].indexed)
                      Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0 : 11),
                        child: InkWell(
                          onTap: () => i == 2
                              ? visit(const WaterTrackerScreen())
                              : go(2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 9,
                                    color: [lime, peach, sky][i],
                                  ),
                                  gap(7),
                                  Text(a.$1, style: type(12, Colors.white70)),
                                ],
                              ),
                              FittedBox(
                                child: Text.rich(
                                  TextSpan(
                                    text: '${a.$2}',
                                    style: type(19, Colors.white),
                                    children: [
                                      TextSpan(
                                        text: ' / ${a.$3}',
                                        style: type(
                                          12,
                                          Colors.white70,
                                          FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          gap(22),
          Row(
            children: [
              Expanded(
                child: actionButton(
                  'Log food',
                  Icons.add,
                  () => addMeal(context, j),
                  bright: true,
                ),
              ),
              gap(10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white30),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 50),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  onPressed: () => waterSheet(context, j),
                  icon: const Icon(Icons.water_drop_outlined, size: 18),
                  label: const Text('Add water'),
                ),
              ),
            ],
          ),
        ],
        color: ink,
        padding: 20,
      ),
      gap(21),
      heading(
        'This week',
        action: TextButton(
          onPressed: () => go(3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$week / ${goals['sessions']} days'),
              gap(4),
              const Icon(Icons.arrow_outward, size: 16),
            ],
          ),
        ),
      ),
      panel(
        [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (int i = 0; i < 7; i++)
                Builder(
                  builder: (c) {
                    final date = DateTime(
                      monday.year,
                      monday.month,
                      monday.day + i,
                    );
                    final done = sessions.contains(day(date)),
                        today = day(date) == j.today;
                    return Expanded(
                      child: Column(
                        children: [
                          Text(
                            DateFormat('E').format(date).substring(0, 1),
                            style: type(11, today ? green : muted),
                          ),
                          gap(8),
                          FittedBox(
                            child: Container(
                              width: 34,
                              height: 34,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: done
                                    ? lime
                                    : today
                                    ? ink
                                    : paper,
                              ),
                              alignment: Alignment.center,
                              child: done
                                  ? const Icon(Icons.check_rounded, size: 19)
                                  : Text(
                                      '${date.day}',
                                      style: type(
                                        13,
                                        today ? Colors.white : ink,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
        tap: () => go(1),
        padding: 15,
      ),
      gap(),
      heroImage(
        'Training  /  ${goals['focus']}',
        'Start a workout',
        'train',
        () => go(1),
      ),
      gap(),
      panel([
        rowLink(
          Icons.auto_awesome_outlined,
          'Ask Flow coach',
          'Plan a workout or meal',
          () => go(4),
          color: lime,
        ),
        rowLink(
          Icons.camera_alt_outlined,
          'Scan a meal',
          planned == 0
              ? 'Identify a dish from a photo'
              : '$planned planned • tap to scan',
          () => addMeal(context, j, start: 'camera'),
          color: peach,
        ),
        rowLink(
          Icons.water_drop_outlined,
          'Water tracker',
          '${max(0, 3000 - j.ml)} ml left today',
          () => visit(const WaterTrackerScreen()),
          color: sky,
        ),
        rowLink(
          Icons.alarm_rounded,
          'Water reminder',
          j.reminderHour == null
              ? 'Set a daily check-in'
              : 'Daily at ${hourLabel(context, j.reminderHour!)}',
          () => reminder(context, j),
          color: lilac,
        ),
      ], padding: 10),
      gap(20),
      heading(
        'Health',
        action: TextButton(
          onPressed: () => visit(const HealthScreen()),
          child: const Text('All tools'),
        ),
      ),
      panel([
        rowLink(
          Icons.monitor_weight_outlined,
          'Body weight',
          j.weights.isEmpty
              ? 'Log weight'
              : '${fmt(j.weights.first['weight'])} kg',
          () => visit(const WeightScreen()),
        ),
        rowLink(
          Icons.monitor_heart_outlined,
          'BMI calculator',
          j.bmi.isEmpty ? 'Calculate BMI' : fmt(j.bmi.first['bmi']),
          () => visit(const BmiCalculatorScreen()),
        ),
        rowLink(
          Icons.local_fire_department_outlined,
          'Calorie calculator',
          j.calories.isEmpty
              ? 'Estimate energy needs'
              : '${j.calories.first['target_calories'].round()} kcal',
          () => visit(const CalorieCalculatorScreen()),
        ),
      ], padding: 10),
      if (activities.isNotEmpty) ...[
        gap(24),
        heading('Recent activity'),
        gap(),
        panel([
          for (final a in activities.take(5))
            ListTile(
              leading: orb(a.icon),
              contentPadding: EdgeInsets.zero,
              title: Text(a.text, style: type(14)),
              trailing: note(DateFormat.MMMd().format(DateTime.parse(a.date))),
            ),
        ]),
      ],
      gap(),
      TextButton.icon(
        onPressed: j.syncing ? null : j.refresh,
        icon: Icon(
          j.synced ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
        ),
        label: Text(
          j.syncing
              ? 'Syncing journal…'
              : j.synced
              ? 'Journal synced'
              : 'Journal saved on this phone • Retry sync',
        ),
      ),
    ], refresh: j.refresh);
  }
}

class _Rings extends CustomPainter {
  final List<double> values;
  _Rings(this.values);
  @override
  void paint(Canvas c, Size s) {
    final middle = s.center(Offset.zero);
    for (int i = 0; i < 3; i++) {
      final r = s.width * (.45 - .12 * i);
      final p = Paint()
        ..strokeWidth = s.width * .087
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xff315048);
      c.drawCircle(middle, r, p);
      c.drawArc(
        Rect.fromCircle(center: middle, radius: r),
        -pi / 2,
        2 * pi * values[i].clamp(0, 1),
        false,
        p..color = [lime, peach, sky][i],
      );
      c.drawCircle(
        middle.translate(0, -r),
        s.width * .0435,
        Paint()..color = p.color,
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => true;
}
