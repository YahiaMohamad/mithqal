import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/forsa.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'forsa_screen.dart';
import '../services/digits.dart';

/// (what to say, a line under it, how many times, title of its narration)
const afterPrayer = <(String, String, int, String)>[
  ('أَسْتَغْفِرُ اللَّهَ', 'وبعدها: اللهم أنت السلام', 3, 'الاستغفار ثلاثًا'),
  ('اللهم أعني على ذكرك', 'وشكرك وحسن عبادتك', 1, 'وصية معاذ'),
  ('آية الكرسي', 'بعد كل صلاة مكتوبة', 1, 'آية الكرسي'),
  ('سبحان الله', '', 33, 'التسبيح ٣٣'),
  ('الحمد لله', '', 33, 'التسبيح ٣٣'),
  ('الله أكبر', '', 33, 'التسبيح ٣٣'),
  (
    'تمام المائة',
    'لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير',
    1,
    'التسبيح ٣٣',
  ),
];

/// Tap a row to count it. The count lives only while the screen is open.
class PrayerView extends StatefulWidget {
  const PrayerView({super.key, required this.all});

  final List<Forsa> all;

  @override
  State<PrayerView> createState() => _PrayerViewState();
}

class _PrayerViewState extends State<PrayerView> {
  final _counts = List.filled(afterPrayer.length, 0);

  void _tap(int i) {
    final (_, _, total, _) = afterPrayer[i];
    if (_counts[i] >= total) return;
    setState(() => _counts[i]++);
    _counts[i] == total
        ? HapticFeedback.mediumImpact()
        : HapticFeedback.selectionClick();
  }

  Forsa _forsa(String title) => widget.all.firstWhere(
    (f) => f.section == 'بعد كل صلاة' && f.title == title,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const Text(
          'بعد الصلاة',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        Text(
          'دوس على السطر لحد ما يخلص',
          style: TextStyle(fontSize: 14, color: c.muted),
        ),
        const SizedBox(height: 12),
        for (final (i, (say, under, total, title)) in afterPrayer.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: SoftCard(
              onTap: () => _tap(i),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'الحديث',
                    onPressed: () => openForsa(context, _forsa(title)),
                    icon: Icon(Icons.menu_book_outlined, color: c.muted),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          say,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (under.isNotEmpty)
                          Text(
                            under,
                            style: TextStyle(fontSize: 13, color: c.muted),
                          ),
                      ],
                    ),
                  ),
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: _counts[i] == total ? c.primary : c.soft,
                    foregroundColor: _counts[i] == total ? c.onPrimary : c.ink,
                    child: Text(
                      _counts[i] == total ? '✓' : ar(total - _counts[i]),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        TextButton(
          onPressed: () =>
              setState(() => _counts.fillRange(0, _counts.length, 0)),
          child: const Text('ابدأ من الأول'),
        ),
      ],
    );
  }
}
