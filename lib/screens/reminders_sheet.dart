import 'package:flutter/material.dart';

import '../services/nudges.dart';
import '../services/platform.dart';
import '../services/store.dart';
import '../services/digits.dart';

/// The general morning and evening openers gave way to the adhkar reminders.
Future<void> endOldOpeners() async {
  for (final slot in const ['morning', 'evening']) {
    if (!Store.instance.reminderOn(slot)) continue;
    // Keeps the person's "on": the adhkar reminder starts on.
    Store.instance.setAzkarAt(slot, Store.instance.azkarAt(slot));
    await Store.instance.saveReminder(
      slot,
      false,
      Store.instance.reminderMinute(slot),
    );
    await Native.setReminder(
      slot: slot,
      on: false,
      minuteOfDay: 0,
      title: '',
      body: '',
      category: 0,
    );
  }
}

/// When to be reminded of the morning and the evening adhkar.
class AzkarReminders extends StatelessWidget {
  const AzkarReminders({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Store.revision,
    builder: (context, _, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(context, 'morning', 'أذكار الصباح'),
        _row(context, 'evening', 'أذكار المساء'),
      ],
    ),
  );

  Widget _row(BuildContext context, String slot, String label) {
    final store = Store.instance;
    final at = store.azkarAt(slot);
    final minute = int.tryParse(at);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label),
        DropdownButton<String>(
          isExpanded: true,
          value: minute == null ? at : 'clock',
          items: [
            for (final MapEntry(:key, :value) in azkarTimes[slot]!.entries)
              DropdownMenuItem(value: key, child: Text(value)),
            DropdownMenuItem(
              value: 'clock',
              child: Text(
                minute == null
                    ? 'بساعة معينة'
                    : 'الساعة ${ar(TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context))}',
              ),
            ),
            const DropdownMenuItem(value: 'off', child: Text('من غير تذكير')),
          ],
          onChanged: (v) async {
            if (v == null) return;
            var chosen = v;
            if (v == 'clock') {
              final from = minute ?? (slot == 'morning' ? 7 * 60 : 17 * 60);
              final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: from ~/ 60, minute: from % 60),
              );
              if (t == null) return;
              chosen = '${t.hour * 60 + t.minute}';
            }
            store.setAzkarAt(slot, chosen);
            if (chosen != 'off') await Native.requestNotifications();
          },
        ),
      ],
    );
  }
}
