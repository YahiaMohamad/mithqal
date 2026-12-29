import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/platform.dart';
import '../services/store.dart';

Future<void> showReminders(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  builder: (_) => const _Reminders(),
);

class _Reminders extends StatefulWidget {
  const _Reminders();

  @override
  State<_Reminders> createState() => _RemindersState();
}

class _RemindersState extends State<_Reminders> {
  bool _refused = false;

  Future<void> _save(String slot, bool on, int minute) async {
    if (on && !await Native.requestNotifications()) {
      setState(() => _refused = true);
      return;
    }
    await Store.instance.saveReminder(slot, on, minute);
    await Native.setReminder(
      slot: slot,
      on: on,
      minuteOfDay: minute,
      title: 'مِثقال',
      body: slot == 'morning' ? 'فرص الصبح مستنياك' : 'اختم يومك بفرصة',
      category: slot == 'morning' ? 1 : 2,
    );
    if (on) Insider.instance.count('reminder_on');
    if (mounted) setState(() => _refused = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'التذكير',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            for (final (slot, label) in const [
              ('morning', 'الصبح'),
              ('evening', 'بالليل'),
            ])
              SwitchListTile(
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
        ),
      ),
    );
  }
}
