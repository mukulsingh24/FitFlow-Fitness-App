import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../services/api_service.dart';
import 'journal.dart';
import 'ui.dart';

String hourLabel(BuildContext c, int h) =>
    TimeOfDay(hour: h, minute: 0).format(c);
Future<void> reminder(BuildContext context, Journal j) async {
  int? selected = j.reminderHour ?? 14;
  String? error;
  await sheet<void>(
    context,
    'Water reminder',
    (c, set) => [
      note(
        'Schedule a daily check-in for your 3,000 ml water goal. Delivery time may vary with battery settings.',
      ),
      gap(),
      DropdownButton<int>(
        isExpanded: true,
        value: selected,
        hint: const Text('Off'),
        items: [
          for (int h = 0; h < 24; h++)
            DropdownMenuItem(value: h, child: Text(hourLabel(c, h))),
        ],
        onChanged: (h) => set(() => selected = h),
      ),
      gap(),
      if (error != null) note(error!),
      actionButton(
        'Save daily reminder',
        Icons.notifications_active_outlined,
        () async {
          try {
            await NotificationService.instance.waterReminder(selected);
            await j.setHour(selected);
            if (c.mounted) Navigator.pop(c);
          } catch (_) {
            if (c.mounted) {
              set(
                () => error =
                    'Could not schedule. Check your notification permissions.',
              );
            }
          }
        },
      ),
      if (j.reminderHour != null)
        TextButton(
          onPressed: () async {
            await NotificationService.instance.waterReminder(null);
            await j.setHour(null);
            if (c.mounted) Navigator.pop(c);
          },
          child: const Text('Turn off reminder'),
        ),
    ],
  );
}

Future<void> waterSheet(
  BuildContext context,
  Journal j, {
  int amount = 250,
}) async {
  String value = '$amount';
  bool busy = false;
  String? error;
  await sheet<void>(
    context,
    'Log water',
    (c, set) => [
      note('${j.ml} ml of your 3,000 ml goal today'),
      gap(),
      number('Amount (ml)', value, (s) => set(() => value = s)),
      gap(),
      if (error != null) note(error!),
      actionButton(
        'Add water',
        Icons.water_drop_outlined,
        busy
            ? null
            : () async {
                final ml = int.tryParse(value);
                if (ml == null || ml <= 0 || ml > 5000) {
                  set(() => error = 'Use 1 to 5,000 ml.');
                  return;
                }
                set(() => busy = true);
                try {
                  await ApiService.addWater(amountMl: ml);
                  if (c.mounted) Navigator.pop(c);
                  await j.refresh();
                } catch (_) {
                  if (c.mounted) {
                    set(() {
                      busy = false;
                      error = 'Unable to save. Check your connection.';
                    });
                  }
                }
              },
      ),
    ],
  );
}
