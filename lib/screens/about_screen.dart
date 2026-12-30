import 'package:flutter/material.dart';

import '../services/store.dart';
import '../theme/app_theme.dart';

/// «عرّفنا عليك»: a few optional questions. A chip tapped again is unanswered.
class AboutForm extends StatelessWidget {
  const AboutForm({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder(
      valueListenable: Store.revision,
      builder: (context, _, _) {
        final store = Store.instance;
        final grown = store.age != 'u18';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'عشان مانقولكش كلام مش بتاعك. جاوب اللي تحبه وسيب الباقي، '
              'وكله بيفضل على موبايلك.',
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
            ..._ask(
              'نكلمك إزاي؟',
              const [('m', 'أخ'), ('f', 'أخت')],
              store.gender,
              (v) => store.gender = v,
            ),
            ..._ask(
              'سنك تقريبا؟',
              const [
                ('u18', 'أقل من ١٨'),
                ('18-30', 'من ١٨ لـ٣٠'),
                ('30+', 'أكبر من ٣٠'),
              ],
              store.age,
              (v) {
                store.age = v;
                if (v == 'u18') {
                  store.status = null;
                  store.answer('hasKids', null);
                }
              },
            ),
            if (grown) ...[
              ..._ask(
                'متجوز؟',
                const [
                  ('married', 'أيوه'),
                  ('engaged', 'خاطب'),
                  ('planning', 'ناوي قريب'),
                  ('single', 'لسه'),
                ],
                store.status,
                (v) => store.status = v,
              ),
              ..._ask(
                'عندك أولاد؟',
                const [(true, 'أيوه'), (false, 'لأ')],
                store.kidsAnswer,
                (v) => store.answer('hasKids', v),
              ),
            ],
            ..._ask(
              'والدك',
              const [(true, 'ربنا يبارك في عمره'), (false, 'الله يرحمه')],
              store.father,
              (v) => store.answer('father', v),
            ),
            ..._ask(
              'والدتك',
              const [(true, 'ربنا يبارك في عمرها'), (false, 'الله يرحمها')],
              store.mother,
              (v) => store.answer('mother', v),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _ask<T>(
    String question,
    List<(T, String)> options,
    T? value,
    void Function(T?) set,
  ) => [
    const SizedBox(height: 18),
    Text(
      question,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 6),
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (key, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: value == key,
            onSelected: (on) => set(on ? key : null),
          ),
      ],
    ),
  ];
}
