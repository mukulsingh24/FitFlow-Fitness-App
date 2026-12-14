import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'journal.dart';
import 'ui.dart';

// AIY Food V1 takes a square 192 px RGB image and emits 2,024 uint8 probabilities.
List<int> classify((Uint8List, Uint8List) input) {
  final decoded = img.decodeImage(input.$1);
  if (decoded == null) throw const FormatException('Unsupported photo');
  final oriented = img.bakeOrientation(decoded);
  final side = min(oriented.width, oriented.height);
  final square = img.copyCrop(
    oriented,
    x: (oriented.width - side) ~/ 2,
    y: (oriented.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final rgb = img
      .copyResize(
        square,
        width: 192,
        height: 192,
        interpolation: img.Interpolation.average,
      )
      .convert(format: img.Format.uint8, numChannels: 3);
  final model = Interpreter.fromBuffer(input.$2);
  try {
    model.getInputTensor(0).setTo(rgb.getBytes(order: img.ChannelOrder.rgb));
    model.invoke();
    return List<int>.of(model.getOutputTensor(0).data);
  } finally {
    model.close();
  }
}

List<String> topLabels(List<int> scores, List<String> labels) {
  final ids = List.generate(scores.length, (i) => i)
    ..sort((a, b) => scores[b].compareTo(scores[a]));
  return [
    for (final i in ids.take(5))
      if (i != 0 && scores[i] >= 4 && !labels[i].startsWith('/')) labels[i],
  ];
}

List<RowData> photoMatches(List<RowData> foods, List<String> labels) {
  final result = <RowData>{};
  for (var l in labels) {
    l = l.toLowerCase();
    final name = switch (l) {
      'white rice' => 'rice',
      'french fries' => 'french fries',
      'fried chicken' ||
      'crispy fried chicken' => 'hot & crispy chicken (1 pc)',
      'puri' => 'bread, puri',
      'chapati' => 'roti',
      'naan bread' => 'naan',
      'yogurt' => 'curd',
      'boiled egg' => 'egg',
      _ => l,
    };
    final exact = foods.where((f) => f['name'].toLowerCase() == name);
    if (exact.isNotEmpty) {
      result.addAll(exact);
      continue;
    }
    final hint =
        [
          'pizza',
          'burger',
          'biryani',
          'paratha',
          'fried rice',
          'samosa',
          'kebab',
          'ice cream',
          'sandwich',
          'spaghetti',
          'pancake',
          'noodles',
          'paneer',
          'salad',
          'chocolate cake',
          'cheesecake',
          'fish curry',
          'dumpling',
          'fried chicken',
          'apple pie',
          'curry',
          'yogurt',
          'soup',
          'bread',
          'pudding',
          'pasta',
          'waffle',
          'cookie',
          'muffin',
          'omelet',
          'steak',
          'sausage',
          'taco',
          'sushi',
          'sauce',
          'dessert',
        ].where(name.contains).firstOrNull ??
        name;
    final candidates =
        foods.where((f) => f['name'].toLowerCase().contains(hint)).toList()
          ..sort((a, b) => a['name'].length.compareTo(b['name'].length) as int);
    result.addAll(candidates.take(2));
  }
  return result.take(6).toList();
}

RowData? product(RowData data) {
  final p = data['product'];
  if (p == null || p['nutriments'] == null) return null;
  final n = p['nutriments'];
  double? read(String key) =>
      parse('${n['${key}_100g']}', max: 5000, zero: true);
  final kj = read('energy-kj') ?? read('energy');
  final k = read('energy-kcal') ?? (kj == null ? null : kj / 4.184);
  final protein = read('proteins'),
      carbs = read('carbohydrates'),
      fat = read('fat');
  final name = (p['product_name'] ?? '').toString().trim();
  if (name.isEmpty ||
      k == null ||
      k > 1000 ||
      protein == null ||
      carbs == null ||
      fat == null ||
      max(protein, max(carbs, fat)) > 100) {
    return null;
  }
  return food(
    name.substring(0, min(150, name.length)),
    '100 g or 100 ml • check label',
    'Open Food Facts',
    k,
    protein,
    carbs,
    fat,
  );
}

Future<RowData?> lookupBarcode(String code) async {
  if (!RegExp(r'^(\d{8}|\d{12,14})$').hasMatch(code)) return null;
  final response = await http
      .get(
        Uri.https('world.openfoodfacts.org', '/api/v2/product/$code.json', {
          'fields': 'product_name,nutriments',
        }),
        headers: {
          'User-Agent':
              'FitFlow/2.0 (github.com/mukulsingh24/FitFlow-App-Sample-)',
        },
      )
      .timeout(const Duration(seconds: 15));
  if (response.statusCode == 404) return null;
  if (response.statusCode != 200) throw Exception();
  return product(jsonDecode(utf8.decode(response.bodyBytes)));
}

class ScanCode extends StatefulWidget {
  const ScanCode({super.key});
  @override
  State<ScanCode> createState() => _ScanCodeState();
}

class _ScanCodeState extends State<ScanCode> {
  bool done = false;
  final controller = MobileScannerController(
    formats: [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan barcode')),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            controller: controller,
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull?.rawValue;
              if (mounted && !done && code != null) {
                done = true;
                Navigator.pop(context, code);
              }
            },
            errorBuilder: (_, _) => const Center(
              child: Text('Camera unavailable. Enter the code below.'),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                note(
                  'Only the barcode is sent to Open Food Facts. Check serving units against the pack.',
                ),
                TextField(
                  keyboardType: TextInputType.number,
                  onSubmitted: (s) {
                    if (!done) {
                      done = true;
                      Navigator.pop(context, s.trim());
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Enter barcode and press done',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class FoodFinder extends StatefulWidget {
  final Journal journal;
  final String? start;
  const FoodFinder(this.journal, {this.start, super.key});
  @override
  State<FoodFinder> createState() => _FoodFinderState();
}

class _FoodFinderState extends State<FoodFinder> {
  String group = 'All', query = '', status = '';
  bool busy = false;
  List<RowData> matches = [];
  Uint8List? photo;
  @override
  void initState() {
    super.initState();
    if (widget.start != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) scan(widget.start!);
      });
    }
  }

  Future<void> scan(String mode) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = '';
      matches = [];
      photo = null;
    });
    try {
      if (mode == 'barcode') {
        final code = await open<String>(context, const ScanCode());
        if (code == null || !mounted) return;
        final item = await lookupBarcode(code);
        if (!mounted) return;
        if (item != null) {
          Navigator.pop(context, item);
          return;
        }
        status =
            'No complete label found. Search or enter the nutrition label below.';
      } else {
        final file = await ImagePicker().pickImage(
          source: mode == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 92,
          requestFullMetadata: false,
        );
        if (file == null) return;
        final bytes = await file.readAsBytes();
        final model = await rootBundle.load('assets/food.tflite');
        final labels = const LineSplitter().convert(
          await rootBundle.loadString('assets/labels.txt'),
        );
        final scores = await compute(classify, (
          bytes,
          model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes),
        ));
        if (!mounted) return;
        photo = bytes;
        final detected = topLabels(scores, labels);
        matches = photoMatches(widget.journal.foods, detected);
        status = detected.isEmpty
            ? 'No clear match. Try a closer photo or search below.'
            : 'Possible match • ${detected.take(3).join(', ')}\n${matches.isEmpty ? 'No matching serving. Search or create a food.' : 'Check the dish and serving before saving.'}';
      }
    } catch (_) {
      status =
          'Could not read ${mode == 'barcode' ? 'the product' : 'this photo'}. Check permissions or use manual entry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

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
    final foods = widget.journal.foods;
    final recent = <String, RowData>{
      for (final e in widget.journal.rows('meal'))
        e['name']: food(
          e['name'],
          e['unit'],
          e['source'],
          e['kcal'],
          e['protein'],
          e['carbs'],
          e['fat'],
        ),
    };
    final found = (group == 'Recent' ? recent.values.toList().reversed : foods)
        .where(
          (f) =>
              (group == 'All' || group == 'Recent' || f['source'] == group) &&
              "${f['source']} ${f['name']}"
                  .toLowerCase()
                  .replaceAll('’', '')
                  .contains(query.replaceAll("'", "").replaceAll('’', '')),
        )
        .toList();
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
                    panel([
                      label('Food scanner'),
                      gap(8),
                      note(
                        'Centre one dish in the frame. Photos stay on this device.',
                      ),
                      gap(),
                      Wrap(
                        alignment: WrapAlignment.spaceAround,
                        children: [
                          for (final a in [
                            ('camera', Icons.photo_camera_outlined, 'Camera'),
                            ('gallery', Icons.photo_outlined, 'Photo'),
                            ('barcode', Icons.qr_code_scanner, 'Barcode'),
                          ])
                            TextButton(
                              onPressed: busy ? null : () => scan(a.$1),
                              child: Column(
                                children: [
                                  orb(a.$2, color: lime),
                                  gap(5),
                                  Text(a.$3),
                                ],
                              ),
                            ),
                        ],
                      ),
                      if (busy) const LinearProgressIndicator(),
                      if (photo != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(
                            photo!,
                            height: 140,
                            fit: BoxFit.cover,
                          ),
                        ),
                      if (status.isNotEmpty) ...[gap(), note(status)],
                      ...matches.map(result),
                    ]),
                    gap(),
                    SearchBar(
                      hintText: 'Search dishes or restaurants',
                      leading: const Icon(Icons.search),
                      elevation: const WidgetStatePropertyAll(0),
                      onChanged: (s) =>
                          setState(() => query = s.toLowerCase().trim()),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final g in [
                            'All',
                            'Recent',
                            'Indian',
                            'KFC',
                            'McDonald’s',
                            'Burger King',
                            'Pizza Hut',
                            'Basics',
                            'USDA',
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
                      'Estimates from Katori (CC BY 4.0), USDA and Indian menus. Portions vary by location.',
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
