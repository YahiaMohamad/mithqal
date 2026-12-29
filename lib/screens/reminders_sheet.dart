import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/platform.dart';
import '../services/store.dart';

Future<void> _set(String slot, bool on, int minute) async {
  await Store.instance.saveReminder(slot, on, minute);
  await Native.setReminder(
    slot: slot,
    on: on,
    minuteOfDay: minute,
    title: 'مِثقال',
    body: slot == 'morning' ? 'فرص الصبح مستنياك' : 'اختم يومك بفرصة',
    category: slot == 'morning' ? 1 : 2,
  );
}

/// The morning and evening openers start on; a choice already made stays.
Future<void> startDailyReminders() async {
  for (final slot in const ['morning', 'evening']) {
    if (Store.instance.reminderChosen(slot)) continue;
    await _set(slot, true, Store.instance.reminderMinute(slot));
  }
}

/// The morning and evening openers, shown inside the habits screen.
class DailyReminders extends StatefulWidget {
  const DailyReminders({super.key});

  @override
  State<DailyReminders> createState() => _RemindersState();
}

class _RemindersState extends State<DailyReminders> {
  bool _refused = false;

  Future<void> _save(String slot, bool on, int minute) async {
    if (on && !await Native.requestNotifications()) {
      setState(() => _refused = true);
      return;
    }
    await _set(slot, on, minute);
    if (on) Insider.instance.count('reminder_on');
    if (mounted) setState(() => _refused = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (slot, label) in const [
          ('morning', 'الصبح'),
          ('evening', 'بالليل'),
        ])
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label),
            subtitle: InkWell(
              onTap: () async {
                final m = store.reminderMinute(slot);
                final t = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                );
                if (t != null) {
                  await _save(slot, true, t.hour * 60 + t.minute);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '${TimeOfDay(hour: store.reminderMinute(slot) ~/ 60, minute: store.reminderMinute(slot) % 60).format(context)} · غيّر الوقت',
                ),
              ),
            ),
            value: store.reminderOn(slot),
            onChanged: (on) => _save(slot, on, store.reminderMinute(slot)),
          ),
        if (_refused)
          const Text('الإشعارات مقفولة. افتحها من إعدادات الموبايل.'),
      ],
    );
  }
}
