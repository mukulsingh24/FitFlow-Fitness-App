import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'journal.dart';
import 'ui.dart';

String photoMonth(DateTime month) => day(month).substring(0, 7);

class PhotoStore {
  final Directory folder;
  PhotoStore(Directory root, String uid)
    : folder = Directory(
        '${root.path}/progress/${utf8.encode(uid).map((v) => v.toRadixString(16).padLeft(2, '0')).join()}',
      );
  File file(DateTime month) => File('${folder.path}/${photoMonth(month)}.jpg');
  Future<List<DateTime>> months() async {
    if (!await folder.exists()) return [];
    final result = <DateTime>[];
    await for (final item in folder.list(followLinks: false)) {
      final name = item.uri.pathSegments.last;
      if (RegExp(r'^\d{4}-\d\d\.jpg$').hasMatch(name)) {
        result.add(DateTime.parse('${name.substring(0, 7)}-01'));
      }
    }
    return result..sort((a, b) => b.compareTo(a));
  }

  Future<void> save(DateTime month, Uint8List bytes) async {
    await folder.create(recursive: true);
    final target = file(month);
    final temp = File('${target.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(target.path);
  }
}

class ProgressPhotos extends StatefulWidget {
  final String uid;
  final DateTime initial;
  const ProgressPhotos(this.uid, this.initial, {super.key});
  @override
  State<ProgressPhotos> createState() => _ProgressPhotosState();
}

class _ProgressPhotosState extends State<ProgressPhotos> {
  late DateTime month = DateTime(widget.initial.year, widget.initial.month);
  PhotoStore? store;
  List<DateTime> months = [];
  bool busy = true;
  bool get current => photoMonth(month) == photoMonth(DateTime.now());
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      store ??= PhotoStore(await getApplicationSupportDirectory(), widget.uid);
      months = await store!.months();
    } catch (_) {
      store = null;
      if (mounted) toast(context, 'Could not open your photos.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pick(ImageSource source) async {
    setState(() => busy = true);
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1440,
        maxHeight: 1920,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null || !mounted) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final save = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            months.contains(month)
                ? 'Replace this month’s photo?'
                : 'Save this month’s photo?',
          ),
          content: Image.memory(bytes, fit: BoxFit.contain),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (save != true || !mounted) return;
      if (!current) {
        toast(
          context,
          'The month changed. Open the current month to add a photo.',
        );
        return;
      }
      await store!.save(month, bytes);
      await FileImage(store!.file(month)).evict();
    } catch (_) {
      if (mounted) {
        toast(
          context,
          'Could not save the photo. Check permissions and available storage.',
        );
      }
    } finally {
      if (mounted) await load();
    }
  }

  Future<void> remove() async {
    final target = month;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          'Delete the ${DateFormat('MMMM yyyy').format(target)} photo?',
        ),
        content: const Text('This permanently removes the FitFlow copy.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => busy = true);
    try {
      final file = store!.file(target);
      await file.delete();
      await FileImage(file).evict();
    } catch (_) {
      if (mounted) toast(context, 'Could not delete this photo.');
    } finally {
      if (mounted) await load();
    }
  }

  Widget photo(DateTime date) {
    final image = FileImage(store!.file(date));
    return Expanded(
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ColoredBox(
                color: ink,
                child: InkWell(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (c) => Dialog.fullscreen(
                      backgroundColor: ink,
                      child: SafeArea(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            InteractiveViewer(
                              child: Image(image: image, fit: BoxFit.contain),
                            ),
                            Align(
                              alignment: Alignment.topRight,
                              child: CloseButton(
                                color: Colors.white,
                                onPressed: () => Navigator.pop(c),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  child: Image(
                    image: image,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          gap(8),
          label(DateFormat('MMM yyyy').format(date)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final previous = months.where((d) => d.isBefore(month)).firstOrNull;
    final exists = months.contains(month);
    return Scaffold(
      appBar: AppBar(title: const Text('Progress photos')),
      body: SafeArea(
        child: busy
            ? const Center(child: CircularProgressIndicator())
            : store == null
            ? Center(child: actionButton('Retry', Icons.refresh, load))
            : page([
                dateSwitch(
                  context,
                  month,
                  (v) => setState(() => month = v),
                  month: true,
                ),
                panel([
                  if (exists) ...[
                    Row(
                      children: [
                        if (previous != null) ...[photo(previous), gap(8)],
                        photo(month),
                      ],
                    ),
                    gap(),
                    note('Tap to enlarge. Pinch to zoom.'),
                  ] else ...[
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Icon(
                        Icons.add_a_photo_outlined,
                        size: 54,
                        color: green,
                      ),
                    ),
                    Text(
                      current
                          ? 'One photo each month'
                          : 'No photo for this month',
                      style: type(19),
                      textAlign: TextAlign.center,
                    ),
                    gap(8),
                    note(
                      current
                          ? 'Try the same pose, lighting and distance each month.'
                          : 'You can add a photo during the current month.',
                    ),
                  ],
                  gap(),
                  if (current) ...[
                    actionButton(
                      exists ? 'Retake photo' : 'Take photo',
                      Icons.camera_alt_outlined,
                      () => pick(ImageSource.camera),
                    ),
                    TextButton.icon(
                      onPressed: () => pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(
                        exists ? 'Replace from gallery' : 'Choose from gallery',
                      ),
                    ),
                  ] else
                    actionButton(
                      'Go to this month',
                      Icons.today,
                      () => setState(() {
                        final now = DateTime.now();
                        month = DateTime(now.year, now.month);
                      }),
                    ),
                  if (exists)
                    TextButton.icon(
                      onPressed: remove,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete selected month'),
                    ),
                ]),
                gap(),
                note(
                  'FitFlow keeps one photo per month for this account on this device. Photos do not sync. Clearing app data or uninstalling can erase them.',
                ),
                if (months.isNotEmpty) ...[
                  gap(20),
                  label('Saved months'),
                  gap(8),
                  SizedBox(
                    height: 52,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: months.length,
                      separatorBuilder: (_, _) => gap(6),
                      itemBuilder: (c, i) => ChoiceChip(
                        label: Text(DateFormat('MMM yyyy').format(months[i])),
                        selected: month == months[i],
                        onSelected: (_) => setState(() => month = months[i]),
                      ),
                    ),
                  ),
                ],
              ]),
      ),
    );
  }
}
