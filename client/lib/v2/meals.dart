import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'journal.dart';
import 'ui.dart';
import 'scan.dart';

String mealTime(int h) => h < 11
    ? 'Breakfast'
    : h < 16
    ? 'Lunch'
    : h < 18
    ? 'Snack'
    : 'Dinner';
Future<bool> addMeal(
  BuildContext context,
  Journal j, {
  String? start,
  RowData? item,
  DateTime? date,
  String? slot,
  bool planned = false,
  double qty = 1,
}) async {
  final f = item ?? await open<RowData>(context, FoodFinder(j, start: start));
  if (!context.mounted || f == null) return false;
  var when = date ?? j.now;
  var meal = slot ?? mealTime(j.now.hour);
  var amount = qty.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
  var plan = planned || day(when).compareTo(j.today) > 0;
  bool saving = false;
  String? error;
  return await sheet<bool>(context, f['name'], (c, set) {
        final q = parse(amount, max: 100);
        final future = day(when).compareTo(j.today) > 0;
        return [
          note("${f['source']}  •  ${f['unit']} per serving"),
          gap(),
          panel([
            label('Estimated nutrition', lime),
            gap(8),
            Text(
              '${(f['kcal'] * (q ?? 0)).round()} kcal',
              style: type(30, Colors.white),
            ),
            gap(6),
            note(
              [
                for (final k in nutrients.skip(1))
                  '${fmt(f[k] * (q ?? 0))} g $k',
              ].join('   '),
              color: Colors.white,
            ),
          ], color: ink),
          gap(),
          number(
            'Servings • use 0.5 for half',
            amount,
            (s) => set(() => amount = s),
          ),
          dateSwitch(
            c,
            when,
            (d) => set(() {
              when = d;
              if (day(d).compareTo(j.today) > 0) plan = true;
            }),
          ),
          choices(slots, meal, (s) => set(() => meal = s)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Plan for later', style: type(15)),
            subtitle: note('Only eaten food counts toward totals.'),
            value: plan,
            onChanged: future ? null : (v) => set(() => plan = v),
          ),
          if (error != null) note(error!),
          actionButton(
            plan
                ? 'Save to meal plan'
                : f['key'] == null
                ? 'Log food'
                : 'Update entry',
            plan ? Icons.event_available : Icons.check,
            q == null || saving
                ? null
                : () async {
                    set(() => saving = true);
                    try {
                      await j.write(
                        {...f}
                          ..remove('key')
                          ..addAll({
                            'kind': 'meal',
                            'day': day(when),
                            'slot': meal,
                            'planned': plan,
                            'qty': q,
                          }),
                        key: f['key'],
                      );
                      if (c.mounted) Navigator.pop(c, true);
                    } catch (_) {
                      if (c.mounted) {
                        set(() {
                          saving = false;
                          error = 'Unable to save on this device. Try again.';
                        });
                      }
                    }
                  },
          ),
        ];
      }) ??
      false;
}

Future<void> goalsSheet(BuildContext context, Journal j) async {
  final values = {
    for (final k in [...nutrients, 'sessions']) k: j.goals[k].toString(),
  };
  String focus = j.goals['focus'], diet = j.goals['diet'];
  String? error;
  await sheet<void>(
    context,
    'Daily targets',
    (c, set) => [
      note(
        'Choose your own targets. Initial values are examples or come from your calorie calculator.',
      ),
      gap(),
      for (final k in values.keys) ...[
        number(
          const {
            'kcal': 'Energy (kcal)',
            'carbs': 'Carbs (g)',
            'protein': 'Protein (g)',
            'fat': 'Fat (g)',
            'sessions': 'Training days per week',
          }[k]!,
          values[k]!,
          (s) => values[k] = s,
        ),
        gap(10),
      ],
      label('Food preference'),
      choices(
        const ['Any', 'Vegetarian', 'Vegan'],
        diet,
        (v) => set(() => diet = v),
      ),
      gap(10),
      label('Training focus'),
      choices(
        const ['Fitness', 'Strength', 'Muscle'],
        focus,
        (v) => set(() => focus = v),
      ),
      gap(),
      if (error != null) note(error!),
      actionButton('Save targets', Icons.check, () async {
        for (final k in values.keys) {
          final n = int.tryParse(values[k]!);
          if (n == null ||
              n <= 0 ||
              n >
                  (k == 'sessions'
                      ? 7
                      : k == 'kcal'
                      ? 50000
                      : 2000)) {
            set(
              () => error = 'Use positive whole numbers and 1–7 training days.',
            );
            return;
          }
        }
        await j.write({
          'kind': 'goals',
          'diet': diet,
          'focus': focus,
          for (final k in values.keys) k: int.parse(values[k]!),
        }, key: 'goals');
        if (c.mounted) Navigator.pop(c);
      }),
      if (j.calories.isNotEmpty)
        TextButton(
          onPressed: () async {
            await j.write(null, key: 'goals');
            if (c.mounted) Navigator.pop(c);
          },
          child: const Text('Reset all targets to calculator & defaults'),
        ),
    ],
  );
}

Widget macros(Map<String, double> t, RowData goals) {
  final left = (goals['kcal'] - t['kcal']).round();
  return panel(
    [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label('Energy eaten', lime),
                gap(6),
                Text(
                  '${t['kcal']!.round()} kcal',
                  style: type(29, Colors.white, FontWeight.w800),
                ),
              ],
            ),
          ),
          Text(
            '${left.abs()} kcal\n${left < 0 ? 'over' : 'left'}',
            textAlign: TextAlign.right,
            style: type(14, Colors.white),
          ),
        ],
      ),
      gap(),
      bar(t['kcal']!, goals['kcal'], lime, track: Colors.white24),
      gap(22),
      Row(
        children: [
          for (final (i, k) in nutrients.skip(1).indexed)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < 2 ? 12 : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label(k, [peach, sky, lilac][i]),
                    gap(5),
                    FittedBox(
                      child: Text(
                        '${t[k]!.round()} / ${goals[k]} g',
                        style: type(15, Colors.white),
                      ),
                    ),
                    gap(8),
                    bar(
                      t[k]!,
                      goals[k],
                      [peach, sky, lilac][i],
                      track: Colors.white24,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ],
    color: ink,
    padding: 21,
  );
}

class Meals extends StatefulWidget {
  final Journal j;
  const Meals(this.j, {super.key});
  @override
  State<Meals> createState() => _MealsState();
}

class _MealsState extends State<Meals> {
  DateTime? selected;
  @override
  Widget build(BuildContext context) {
    final j = widget.j;
    final date = selected ?? j.now;
    final entries = j.meals(day(date));
    final planned = entries
        .where((e) => e['planned'])
        .fold<double>(0, (s, e) => s + e['kcal'] * e['qty']);
    return page([
      heading(
        'Meals',
        size: 32,
        action: IconButton.filledTonal(
          tooltip: 'Daily targets',
          onPressed: () => goalsSheet(context, j),
          icon: const Icon(Icons.tune_rounded),
        ),
      ),
      dateSwitch(context, date, (d) => setState(() => selected = d)),
      macros(totals(entries), j.goals),
      gap(),
      heroImage(
        'On-device scanner',
        'Snap a meal',
        'veg',
        () => addMeal(context, j, date: date, start: 'camera'),
      ),
      gap(),
      Row(
        children: [
          Expanded(
            child: actionButton(
              'Add food',
              Icons.add,
              () => addMeal(context, j, date: date),
            ),
          ),
          gap(8),
          Expanded(
            child: actionButton(
              'Barcode',
              Icons.qr_code_scanner,
              () => addMeal(context, j, date: date, start: 'barcode'),
              bright: true,
            ),
          ),
        ],
      ),
      gap(24),
      heading(
        'Meal plan',
        action: TextButton(
          onPressed: () => addMeal(context, j, date: date, planned: true),
          child: const Text('+ Plan food'),
        ),
      ),
      if (planned > 0)
        note('${planned.round()} kcal planned • excluded from totals'),
      for (final (i, slot) in slots.indexed) ...[
        gap(10),
        panel([
          Row(
            children: [
              orb(
                [
                  Icons.wb_twilight,
                  Icons.wb_sunny_outlined,
                  Icons.nightlight_outlined,
                  Icons.apple,
                ][i],
                color: [peach, lime, lilac, sky][i],
              ),
              gap(10),
              Expanded(child: Text(slot, style: type(17))),
              IconButton(
                tooltip: 'Add to $slot',
                onPressed: () => addMeal(context, j, date: date, slot: slot),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          for (final e in entries.where((e) => e['slot'] == slot)) ...[
            const Divider(height: 24),
            InkWell(
              onTap: () => addMeal(
                context,
                j,
                item: e,
                slot: slot,
                date: date,
                planned: e['planned'],
                qty: e['qty'].toDouble(),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (e['planned']) label('Planned'),
                        Text(e['name'], style: type(15)),
                        note(
                          "${fmt(e['qty'])} × ${e['unit']} • ${(e['qty'] * e['kcal']).round()} kcal",
                        ),
                      ],
                    ),
                  ),
                  if (e['planned'] && day(date).compareTo(j.today) <= 0)
                    IconButton(
                      tooltip: 'Mark eaten',
                      onPressed: () => j.write(
                        {...e, 'planned': false}..remove('key'),
                        key: e['key'],
                      ),
                      icon: const Icon(
                        Icons.check_circle_outline,
                        color: green,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Remove food',
                    onPressed: () => removeEntry(context, j, e),
                    icon: const Icon(Icons.close, size: 19),
                  ),
                ],
              ),
            ),
          ],
        ], padding: 14),
      ],
      gap(),
      note(
        '${DateFormat.MMMd().format(date)} • ${j.synced ? 'Synced with your account' : 'Saved on this device'}',
      ),
    ], refresh: j.refresh);
  }
}
