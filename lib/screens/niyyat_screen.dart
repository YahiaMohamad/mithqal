import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/niyyat.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';

/// Intentions: work first (general, then an optional job), then the family.
class NiyyatScreen extends StatelessWidget {
  const NiyyatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('نياتك')),
      body: ValueListenableBuilder(
        valueListenable: Store.revision,
        builder: (context, _, _) {
          final job = Store.instance.job;
          final own = niyyaOfJob(job);
          final store = Store.instance;
          final family = [
            if (store.married) ...[
              ...coupleNiyyat,
              if (store.gender == 'm') ...husbandNiyyat,
              if (store.gender == 'f') ...wifeNiyyat,
            ],
          ];
          final kids = store.hasKids ? kidsNiyyat : const <Niyya>[];
          final hasWeak = [...family, ...kids].any((n) => n.weak);
          bool shown(Niyya n) => !n.weak || store.showWeak == true;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _title('في الشغل'),
              if (own != null) _card(context, own),
              for (final n in generalNiyyat) _card(context, n),
              const SizedBox(height: 12),
              const Text(
                'شغال إيه؟ (لو حابب)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              Text(
                'اختار لو شغلك من دول، عشان نزوّدك بنية تخصه.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (key, label, _) in jobNiyyat)
                    ChoiceChip(
                      label: Text(label),
                      selected: job == key,
                      onSelected: (on) {
                        if (on) Insider.instance.count('job_set');
                        Store.instance.job = on ? key : null;
                      },
                    ),
                ],
              ),
              const SizedBox(height: 24),
              _title('في بيتك (لو حابب)'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilterChip(
                    label: const Text('متجوز'),
                    selected: store.married,
                    onSelected: (on) => store.married = on,
                  ),
                  FilterChip(
                    label: const Text('عندي أولاد'),
                    selected: store.hasKids,
                    onSelected: (on) => store.hasKids = on,
                  ),
                  if (store.married)
                    for (final (key, label) in const [
                      ('m', 'راجل'),
                      ('f', 'ست'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: store.gender == key,
                        onSelected: (on) => store.gender = on ? key : null,
                      ),
                ],
              ),
              const SizedBox(height: 8),
              if (hasWeak && store.showWeak == null) _askWeak(context),
              if (family.isNotEmpty) _title('للجواز'),
              for (final n in family.where(shown)) _card(context, n),
              if (kids.isNotEmpty) _title('للأولاد'),
              for (final n in kids.where(shown)) _card(context, n),
            ],
          );
        },
      ),
    );
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
    ),
  );

  Widget _askWeak(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'فيه مرويّات في فضائل الأعمال إسنادها فيه ضعف خفيف',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          const Text(
            'أكثر أهل العلم على العمل بيها للترغيب، من غير ما نجزم إن النبي ﷺ قالها. تحب تشوفها؟',
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => Store.instance.showWeak = true,
            child: const Text('أيوه، وعلّمها لي'),
          ),
          TextButton(
            onPressed: () => Store.instance.showWeak = false,
            child: const Text('الصحيح والحسن بس'),
          ),
        ],
      ),
    ),
  );

  Widget _card(BuildContext context, Niyya n) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (n.weak)
              Text(
                'رُوي',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
            Text(
              n.text,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              '«${n.hadith}»',
              style: const TextStyle(
                fontFamily: kReadFont,
                fontSize: 20,
                height: 1.9,
              ),
            ),
            Text(n.reference, style: TextStyle(fontSize: 12, color: c.muted)),
          ],
        ),
      ),
    );
  }
}
