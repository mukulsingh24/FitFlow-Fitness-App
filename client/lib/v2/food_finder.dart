import 'package:flutter/material.dart';
import 'journal.dart';
import 'ui.dart';

const _aliases = {
  'White rice (raw)': ['uncooked white rice'],
  'Brown rice (raw)': ['uncooked brown rice'],
  'Rice': ['white rice', 'cooked rice', 'chawal', 'steamed rice'],
  'Brown rice': ['cooked brown rice', 'brown chawal'],
  'Roti': ['chapati', 'chapatti', 'phulka'],
  'Curd': ['dahi', 'yogurt', 'yoghurt'],
  'Milk': ['doodh'],
  'Chana masala': ['chole', 'chhole'],
  'Chickpeas': ['kabuli chana'],
  'Paneer': ['cottage cheese'],
  'Egg': ['boiled egg', 'anda'],
  'Pani puri': ['golgappa', 'puchka', 'panipuri'],
  'Poppadom': ['papad', 'papadum'],
  'Whey protein': ['protein powder', 'whey concentrate', 'whey protein powder'],
  'Peanut butter': ['peanutbutter', 'groundnut butter'],
  'Oats': ['oatmeal rolled oats'],
  'Soya chunks': ['soy chunks', 'soya nuggets', 'nutri'],
  'Besan chilla': ['besan cheela'],
  'Moong dal chilla': ['moong dal cheela'],
  'Chaas': ['buttermilk'],
  'Atta': ['whole wheat flour'],
  'Besan': ['gram flour'],
  'Ghee': ['clarified butter'],
  'Butter': ['makhan', 'makkhan'],
  'Jaggery': ['gur', 'gud'],
  'Chai': ['milk tea'],
  'Khichdi': ['khichadi', 'khichri', 'moong dal khichdi'],
  'Bhindi masala': ['okra', 'ladies finger'],
  'Makhana': ['fox nuts'],
  'Poha': ['flattened rice'],
  'Puri': ['poori'],
  'Almonds': ['badam'],
  'Peanuts': ['groundnuts', 'moongfali'],
  'Cashews': ['kaju'],
  'Flax seeds': ['alsi'],
};

String _normalize(String text) => text
    .toLowerCase()
    .replaceAll(RegExp("['’]"), '')
    .replaceAll(RegExp(r'[\s-]+'), ' ')
    .trim();

List<RowData> searchFoods(Iterable<RowData> foods, String query) {
  final term = _normalize(query);
  if (term.isEmpty) return foods.toList();
  final words = term.split(' ');
  final exact = <RowData>[],
      alternate = <RowData>[],
      prefix = <RowData>[],
      other = <RowData>[];
  for (final f in foods) {
    final name = _normalize(f['name']);
    final aliases = _aliases[f['name']] ?? const <String>[];
    if (name == term) {
      exact.add(f);
    } else if (aliases.contains(term)) {
      alternate.add(f);
    } else if (name.startsWith(term)) {
      prefix.add(f);
    } else {
      final text = "$name ${aliases.join(' ')} ${_normalize(f['source'])}";
      if (words.every(text.contains)) other.add(f);
    }
  }
  return [...exact, ...alternate, ...prefix, ...other];
}

class FoodFinder extends StatefulWidget {
  final Journal journal;
  const FoodFinder(this.journal, {super.key});
  @override
  State<FoodFinder> createState() => _FoodFinderState();
}

class _FoodFinderState extends State<FoodFinder> {
  String group = 'All', query = '';

  Future<void> custom() async {
    final fields = [
      'Food name',
      'Serving',
      'Calories',
      'Protein (g)',
      'Carbs (g)',
      'Fat (g)',
    ];
    final values = List.filled(6, '');
    String? error;
    final item = await sheet<RowData>(
      context,
      'Custom food',
      (c, set) => [
        for (int i = 0; i < 6; i++) ...[
          TextField(
            maxLength: i < 2 ? 140 : 8,
            keyboardType: i < 2
                ? TextInputType.text
                : const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: fields[i], counterText: ''),
            onChanged: (s) => values[i] = s.trim(),
          ),
          gap(10),
        ],
        if (error != null) note(error!),
        actionButton('Use serving', Icons.check, () {
          final v = values
              .skip(2)
              .map((s) => parse(s, max: 5000, zero: true))
              .toList();
          if (values.contains('') || v.contains(null)) {
            set(
              () => error =
                  'Fill all fields using non-negative numbers up to 5000.',
            );
            return;
          }
          Navigator.pop(
            c,
            food(values[0], values[1], 'Custom', v[0]!, v[1]!, v[2]!, v[3]!),
          );
        }),
      ],
    );
    if (item != null && mounted) Navigator.pop(context, item);
  }

  Widget result(RowData f) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(f['name'], style: type(15)),
    subtitle: note("${f['source']} · ${f['unit']}"),
    trailing: Text("${f['kcal'].round()} kcal", style: type(13, green)),
    onTap: () => Navigator.pop(context, f),
  );
  @override
  Widget build(BuildContext context) {
    final foods = group == 'Recent'
        ? {
            for (final e in widget.journal.rows('meal'))
              if (e['source'] != 'USDA')
                e['name']: food(
                  e['name'],
                  e['unit'],
                  e['source'],
                  e['kcal'],
                  e['protein'],
                  e['carbs'],
                  e['fat'],
                ),
          }.values.toList().reversed
        : widget.journal.foods.where(
            (f) => group == 'All' || f['source'] == group,
          );
    final found = searchFoods(foods, query);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Find food'),
        actions: [
          TextButton.icon(
            onPressed: custom,
            label: const Text('Custom'),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: found.length + 1,
          itemBuilder: (c, i) => i > 0
              ? result(found[i - 1])
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SearchBar(
                      hintText: 'Search foods or restaurants',
                      leading: const Icon(Icons.search),
                      elevation: const WidgetStatePropertyAll(0),
                      onChanged: (s) => setState(() => query = s),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final g in [
                            'All',
                            'Recent',
                            'Indian',
                            'Basics',
                            'KFC',
                            'McDonald’s',
                            'Burger King',
                            'Pizza Hut',
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(g),
                                selected: group == g,
                                showCheckmark: false,
                                onSelected: (_) => setState(() => group = g),
                              ),
                            ),
                        ],
                      ),
                    ),
                    note(
                      'Estimates per serving · Includes Katori (CC BY 4.0). Check packaged food labels.',
                    ),
                    if (found.isEmpty) ...[
                      gap(),
                      note(
                        'No matches. Try another search or add a custom food.',
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
