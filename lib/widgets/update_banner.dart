import 'package:flutter/material.dart';

import '../services/digits.dart';
import '../services/updater.dart';
import 'brand.dart';

class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Updater.instance,
    builder: (context, _) {
      final u = Updater.instance;
      final (text, action, run) = switch (u.phase) {
        UpdatePhase.none => ('', '', null),
        UpdatePhase.available => ('فيه تحديث جديد', 'حدّث دلوقتي', u.download),
        UpdatePhase.downloading => (
          'بننزّل التحديث ${ar((u.progress * 100).round())}٪',
          '',
          null,
        ),
        UpdatePhase.ready => (
          'التحديث جاهز. التطبيق هيتقفل ويتحدّث، افتحه تاني بعد ثواني.',
          'ثبّت',
          u.install,
        ),
        UpdatePhase.failed => ('التحديث ما نزلش', 'جرّب تاني', u.download),
        UpdatePhase.noSpace => ('مفيش مساحة كفاية', 'جرّب تاني', u.download),
      };
      if (text.isEmpty) return const SizedBox.shrink();
      return SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(text)),
            if (run != null) TextButton(onPressed: run, child: Text(action)),
          ],
        ),
      );
    },
  );
}
