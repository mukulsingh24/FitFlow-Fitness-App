import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../services/api_service.dart';
import 'journal.dart';
import 'ui.dart';

String intervalLabel(int hours) =>
    hours == 1 ? 'Every hour' : 'Every $hours hours';

class WaterReminders extends StatelessWidget {
  final Journal journal;
  const WaterReminders(this.journal, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: journal,
    builder: (context, _) {
      final hours = journal.reminderInterval;
      return panel([
        rowLink(
          Icons.notifications_active_outlined,
          'Water reminders',
          hours == null ? 'Off · Choose an interval' : intervalLabel(hours),
          () => edit(context),
          color: sky,
        ),
      ], padding: 8);
    },
  );

  Future<void> edit(BuildContext context) async {
    final previous = journal.reminderInterval;
    int selected = previous ?? 2;
    bool saving = false;
    String? error;
    await sheet<void>(context, 'Water reminders', (c, set) {
      Future<void> save(int? hours) async {
        set(() => saving = true);
        final service = NotificationService.instance;
        try {
          await service.waterReminder(hours);
          try {
            await journal.setReminderInterval(hours);
          } catch (_) {
            await service.waterReminder(previous);
            rethrow;
          }
          if (c.mounted) Navigator.pop(c);
        } catch (_) {
          if (c.mounted) {
            set(() {
              error =
                  'Could not update reminders. Check notification permissions and try again.';
              saving = false;
            });
          }
        }
      }

      return [
        note(
          'Repeat around the clock, starting from when you save. Battery settings may delay notifications.',
        ),
        gap(),
        DropdownButtonFormField<int>(
          initialValue: selected,
          decoration: const InputDecoration(labelText: 'Reminder interval'),
          menuMaxHeight: 290,
          items: [
            for (int h = 1; h <= 24; h++)
              DropdownMenuItem(value: h, child: Text(intervalLabel(h))),
          ],
          onChanged: saving ? null : (h) => set(() => selected = h!),
        ),
        gap(),
        if (error != null) ...[
          note(error!, color: Theme.of(c).colorScheme.error),
          gap(),
        ],
        actionButton(
          'Save reminder',
          Icons.notifications_active_outlined,
          saving ? null : () => save(selected),
        ),
        if (previous != null)
          TextButton(
            onPressed: saving ? null : () => save(null),
            child: const Text('Turn off reminders'),
          ),
      ];
    });
  }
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
