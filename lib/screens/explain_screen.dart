import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import '../widgets/top_bar.dart';

/// «اشرح لي التطبيق»: what each part is for, in a few lines.
class ExplainScreen extends StatelessWidget {
  const ExplainScreen({super.key});

  static const _parts = [
    ('دلوقتي', 'فرصة أجر تناسب الساعة اللي انت فيها، بحديثها ومصدره.'),
    ('المواقف', 'داخل على إيه؟ خارج، نازل الشغل، تعبان… ولكل موقف فرصه.'),
    ('الفضائل', 'كل الفرص مرتبة، وتقدر تدوّر فيها.'),
    (
      'التذكيرات',
      'من «الإعدادات»: عرّفنا البيت والمسجد ومواعيدك، ونفكرك في وقتها. '
          'واقفل اللي مش عايزه.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 0,
      title: const Text('اشرح لي التطبيق'),
      actions: const [FeedbackButton()],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (title, text) in _parts)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      text,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.8,
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
