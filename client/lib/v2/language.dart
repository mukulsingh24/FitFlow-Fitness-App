import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

// Semantic routing only. The model cannot execute actions or invent health data.
const examples = <String, List<String>>{
  'train': [
    'Build my next workout routine for the gym',
    'What exercises should I do today?',
    'Create a strength training plan',
  ],
  'suggest': [
    'Recommend a high protein meal for dinner',
    'What should I eat for breakfast?',
    'Give me a diet plan for today',
  ],
  'nutrition': [
    'How many calories do I have left?',
    'Show my macros and protein intake today',
    'How much protein do I have left?',
    'How many calories have I eaten?',
  ],
  'food': ['Add a food to my meal log', 'I ate two servings for lunch'],
  'photo': ['Estimate calories from a photo of my food'],
  'barcode': ['Scan the barcode on my food packet'],
  'water': ['Track how much water I drank today', 'Log hydration'],
  'weight': ['Record my body weight in kilograms'],
  'measure': ['Track waist size and body measurements'],
  'records': ['What are my personal records for lifting?', 'Show my PRs'],
  'max': ['Calculate the most I can lift for one rep'],
  'progress': ['Show my progress and monthly workout statistics'],
  'goals': ['Change my daily nutrition goals and preferences'],
  'bmi': ['Calculate my body mass index'],
  'reminder': ['Remind me to drink water'],
};
List<int> tokenize(String text, Map<String, int> vocab) {
  final ids = <int>[101];
  for (final match in RegExp(
    r"[a-z0-9]+|[^\sa-z0-9]",
  ).allMatches(text.toLowerCase())) {
    final word = match[0]!;
    final parts = <int>[];
    int i = 0;
    while (i < word.length) {
      int end = min(i + 100, word.length);
      while (end > i &&
          !vocab.containsKey((i == 0 ? '' : '##') + word.substring(i, end))) {
        end--;
      }
      if (end == i) {
        parts
          ..clear()
          ..add(100);
        break;
      }
      parts.add(vocab[(i == 0 ? '' : '##') + word.substring(i, end)]!);
      i = end;
    }
    ids.addAll(parts);
    if (ids.length >= 127) break;
  }
  return [...ids.take(127), 102];
}

typedef Embeddings = Map<String, List<List<double>>>;
(String?, Embeddings) _infer((Uint8List, String, String, Embeddings) input) {
  final model = Interpreter.fromBuffer(input.$1);
  try {
    final tokens = const LineSplitter().convert(input.$2);
    final vocab = {for (final (i, t) in tokens.indexed) t: i};
    List<double> embed(String text) {
      final ids = tokenize(text, vocab);
      final data = Int64List(128)..setAll(0, ids);
      final mask = Int64List(128)..fillRange(0, ids.length, 1);
      model.getInputTensor(0).setTo(data.buffer);
      model.getInputTensor(1).setTo(mask.buffer);
      model.invoke();
      final bytes = Uint8List.fromList(model.getOutputTensor(0).data);
      final v = bytes.buffer.asFloat32List();
      final norm = sqrt(v.fold<double>(0, (s, a) => s + a * a));
      return [for (final x in v) x / norm];
    }

    final query = embed(input.$3);
    final vectors = input.$4;
    double best = .39;
    String? intent;
    for (final entry in examples.entries) {
      final matches = vectors.putIfAbsent(
        entry.key,
        () => entry.value.map(embed).toList(),
      );
      for (final v in matches) {
        double score = 0;
        for (int i = 0; i < v.length; i++) {
          score += query[i] * v[i];
        }
        if (score > best) {
          best = score;
          intent = entry.key;
        }
      }
    }
    return (intent, vectors);
  } finally {
    model.close();
  }
}

class Language {
  Embeddings _vectors = {};
  bool loaded = false;
  // Precomputed MiniLM embeddings of the example sentences only.
  // Regenerate with the Android model test when changing examples.
  Future<Embeddings> _precomputed() async {
    if (const bool.fromEnvironment('EXPORT_INTENTS')) return {};
    final data = jsonDecode(await rootBundle.loadString('assets/intents.json'));
    return {
      for (final e in examples.entries)
        if (data[e.key]?.length == e.value.length)
          e.key: [
            for (final encoded in data[e.key])
              Float32List.view(base64Decode(encoded).buffer, 0, 384).toList(),
          ],
    };
  }

  @visibleForTesting
  Embeddings get prototypes => _vectors;
  Future<String?> intent(String text) async {
    try {
      if (!loaded) _vectors = await _precomputed();
      final model = await rootBundle.load('assets/coach.tflite');
      final vocab = await rootBundle.loadString('assets/vocab.txt');
      final (intent, cache) = await compute(_infer, (
        model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes),
        vocab,
        text,
        _vectors,
      ));
      _vectors = cache;
      loaded = true;
      return explicitIntent(text) ?? intent ?? fallback(text);
    } catch (e) {
      debugPrint('On-device semantic routing unavailable (${e.runtimeType})');
    }
    return explicitIntent(text) ?? fallback(text);
  }
}

String? explicitIntent(String query) {
  final s = query.toLowerCase();
  if (RegExp(r'\b(prs?|personal (records?|bests?))\b').hasMatch(s)) {
    return 'records';
  }
  if (RegExp(r'\b(1rm|one.rep max)\b').hasMatch(s)) return 'max';
  if (RegExp(r'\b(calories?|protein|macros?)\b').hasMatch(s) &&
      RegExp(
        r'\b(left|remaining|eaten|logged|intake|so far|consumed)\b',
      ).hasMatch(s)) {
    return 'nutrition';
  }
  if (RegExp(r'\b(remind|reminder)\b').hasMatch(s)) return 'reminder';
  if (RegExp(r'\b(barcode|scan code)\b').hasMatch(s)) return 'barcode';
  if (RegExp(r'\b(photograph|photo|camera|picture)\b').hasMatch(s)) {
    return 'photo';
  }
  return null;
}

String? fallback(String query) {
  final s = query.toLowerCase();
  for (final (pattern, key) in [
    ('remind', 'reminder'),
    ('barcode', 'barcode'),
    ('photo|camera|picture', 'photo'),
    ('1rm|rep max', 'max'),
    ('record|\\bprs?\\b', 'records'),
    ('bmi', 'bmi'),
    ('waist|measur', 'measure'),
    ('water|drank|hydrat', 'water'),
    ('goal|target', 'goals'),
    ('workout|train|exercise|gym|push|pull|legs', 'train'),
    ('weight', 'weight'),
    ('progress|stats|month', 'progress'),
    (r'\bate\b|log food', 'food'),
    ('suggest|recommend|meal|diet|dinner|eat', 'suggest'),
    ('protein|macro|calorie', 'nutrition'),
  ]) {
    if (RegExp(pattern).hasMatch(s)) return key;
  }
  return null;
}
