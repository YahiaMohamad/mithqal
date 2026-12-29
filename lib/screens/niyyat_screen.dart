import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/niyyat.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';

/// Work intentions: the general ones first, then an optional job.
class NiyyatScreen extends StatelessWidget {
  const NiyyatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('نيتك في الشغل')),
      body: ValueListenableBuilder(
        valueListenable: Store.revision,
        builder: (context, _, _) {
          final job = Store.instance.job;
          final own = niyyaOfJob(job);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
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
            ],
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, Niyya n) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
