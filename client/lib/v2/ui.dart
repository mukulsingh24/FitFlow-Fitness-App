import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'journal.dart';

const ink = Color(0xff112d28),
    green = Color(0xff086651),
    lime = Color(0xffccf668),
    paper = Color(0xfff5f6f1),
    haze = Color(0xffe5eee6),
    muted = Color(0xff5c706a),
    peach = Color(0xffffac7f),
    sky = Color(0xff91d6ff),
    lilac = Color(0xffd8d1fd),
    line = Color(0xffe1e7df);
TextStyle type(
  double size, [
  Color color = ink,
  FontWeight weight = FontWeight.w700,
]) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: size >= 24 ? -1.1 : -.15,
  height: 1.28,
);
ThemeData fitTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: green).copyWith(
    primary: green,
    secondary: ink,
    surface: Colors.white,
    onSurface: ink,
  );
  return ThemeData(
    fontFamily: 'Manrope',
    useMaterial3: true,
    scaffoldBackgroundColor: paper,
    colorScheme: scheme,
    dividerColor: line,
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: type(21),
      centerTitle: false,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: Colors.white,
        minimumSize: const Size(50, 50),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: type(15),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paper,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.all(15),
    ),
    chipTheme: ChipThemeData(
      selectedColor: lime,
      backgroundColor: Colors.white,
      labelStyle: type(13),
      side: const BorderSide(color: line),
      shape: const StadiumBorder(),
    ),
  );
}

Widget gap([double h = 14]) => SizedBox(height: h, width: h);
Widget note(String s, {Color color = muted}) =>
    Text(s, style: type(13, color, FontWeight.w500));
Widget label(String s, [Color c = green]) => Text(
  s.toUpperCase(),
  style: type(10.5, c, FontWeight.w800).copyWith(letterSpacing: 1.5),
);
Widget heading(String s, {Widget? action, double size = 21}) => Row(
  children: [
    Expanded(child: Text(s, style: type(size, ink, FontWeight.w800))),
    ?action,
  ],
);
Widget panel(
  List<Widget> children, {
  Color color = Colors.white,
  double padding = 18,
  VoidCallback? tap,
}) => Material(
  color: color,
  borderRadius: BorderRadius.circular(24),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: tap,
    child: Padding(
      padding: EdgeInsets.all(padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    ),
  ),
);
Widget orb(
  IconData icon, {
  Color color = haze,
  Color fg = ink,
  double size = 42,
}) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  child: Icon(icon, size: size * .49, color: fg),
);
Widget rowLink(
  IconData icon,
  String title,
  String sub,
  VoidCallback tap, {
  Widget? end,
  Color color = haze,
}) => ListTile(
  onTap: tap,
  contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  leading: orb(icon, color: color),
  title: Text(title, style: type(15)),
  subtitle: sub.isEmpty ? null : note(sub),
  trailing: end ?? const Icon(Icons.chevron_right_rounded, color: muted),
);
Widget bar(num current, num total, Color color, {Color track = haze}) =>
    LinearProgressIndicator(
      value: total > 0 ? (current / total).clamp(0.0, 1.0) : 0,
      backgroundColor: track,
      color: color,
      borderRadius: BorderRadius.circular(8),
      minHeight: 7,
    );
Widget actionButton(
  String text,
  IconData icon,
  VoidCallback? tap, {
  bool bright = false,
}) => FilledButton.icon(
  onPressed: tap,
  style: bright
      ? FilledButton.styleFrom(backgroundColor: lime, foregroundColor: ink)
      : null,
  icon: Icon(icon, size: 20),
  label: Text(text),
);
Widget page(List<Widget> children, {Future<void> Function()? refresh}) {
  final body = ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
    children: children,
  );
  return refresh == null
      ? body
      : RefreshIndicator(onRefresh: refresh, child: body);
}

void toast(BuildContext c, String message) {
  if (c.mounted) {
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

Future<T?> open<T>(BuildContext c, Widget body) =>
    Navigator.push<T>(c, MaterialPageRoute(builder: (_) => body));
Future<T?> sheet<T>(
  BuildContext context,
  String title,
  List<Widget> Function(BuildContext, StateSetter) content,
) => showModalBottomSheet<T>(
  context: context,
  backgroundColor: Colors.white,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (c) => StatefulBuilder(
    builder: (c, set) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        0,
        22,
        MediaQuery.viewInsetsOf(c).bottom + 28 + MediaQuery.paddingOf(c).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(
            title,
            size: 24,
            action: IconButton(
              onPressed: () => Navigator.pop(c),
              icon: const Icon(Icons.close),
            ),
          ),
          gap(),
          ...content(c, set),
        ],
      ),
    ),
  ),
);
Widget choices(
  Iterable<String> values,
  String selected,
  ValueChanged<String> select,
) => Wrap(
  spacing: 6,
  children: [
    for (final v in values)
      ChoiceChip(
        showCheckmark: false,
        label: Text(v),
        selected: selected == v,
        onSelected: (_) => select(v),
      ),
  ],
);
Widget number(String title, String initial, void Function(String) change) =>
    TextFormField(
      initialValue: initial,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: title),
      onChanged: change,
    );
double? parse(String v, {num max = 400, bool zero = false}) {
  final n = double.tryParse(v.trim().replaceAll(',', '.'));
  return n == null || !n.isFinite || n > max || n < 0 || (!zero && n == 0)
      ? null
      : n;
}

Widget dateSwitch(
  BuildContext context,
  DateTime date,
  ValueChanged<DateTime> select, {
  bool month = false,
}) {
  DateTime shift(int i) => month
      ? DateTime(date.year, date.month + i)
      : DateTime(date.year, date.month, date.day + i);
  final next = shift(1);
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      IconButton(
        onPressed: () => select(shift(-1)),
        icon: const Icon(Icons.chevron_left),
      ),
      Flexible(
        child: TextButton(
          onPressed: () async {
            final chosen = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: DateTime(1900),
              lastDate: month
                  ? DateTime.now()
                  : DateTime(DateTime.now().year + 3),
            );
            if (chosen != null && context.mounted) {
              select(month ? DateTime(chosen.year, chosen.month) : chosen);
            }
          },
          child: Text(
            DateFormat(month ? 'MMMM yyyy' : 'EEE, d MMM yyyy').format(date),
            style: type(15),
          ),
        ),
      ),
      IconButton(
        onPressed:
            next.isAfter(
              month ? DateTime.now() : DateTime(DateTime.now().year + 3),
            )
            ? null
            : () => select(next),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

Widget brand() => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Transform(
      transform: Matrix4.skewX(-.27),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final h in [14.0, 25.0, 20.0])
            Container(
              height: h,
              width: 6,
              margin: const EdgeInsets.only(right: 2),
              color: green,
            ),
        ],
      ),
    ),
    gap(9),
    Text('FitFlow', style: type(24, ink, FontWeight.w800)),
  ],
);
Widget heroImage(
  String overline,
  String title,
  String asset,
  VoidCallback tap,
) => ClipRRect(
  borderRadius: BorderRadius.circular(24),
  child: Material(
    color: ink,
    child: Ink.image(
      image: AssetImage('assets/$asset.jpg'),
      fit: BoxFit.cover,
      alignment: const Alignment(0, -.19),
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xff112d28), Color(0xbb112d28), Color(0x15112d28)],
            stops: [0, .47, 1],
          ),
        ),
        child: InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label(overline, lime),
                      gap(13),
                      Text(
                        title,
                        style: type(25, Colors.white, FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                orb(Icons.arrow_outward_rounded, color: lime),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
Future<void> removeEntry(BuildContext context, Journal j, RowData e) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Remove this entry?'),
      content: Text(e['name'] ?? e['metric']),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (ok == true) await j.write(null, key: e['key']);
}
