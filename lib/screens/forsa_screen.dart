import 'package:flutter/material.dart';

import '../services/forsa.dart';
import '../services/insider.dart';
import '../services/platform.dart';
import '../services/share_image.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'feedback_screen.dart';

void openForsa(BuildContext context, Forsa forsa) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => TrackScreen('forsa', child: ForsaScreen(forsa)),
  ),
);

Future<void> markDone(Forsa forsa) async {
  final adding = !Store.instance.doneToday.contains(forsa.id);
  await Store.instance.toggle(forsa.id);
  if (adding) Insider.instance.count('forsa_done');
}

class ForsaScreen extends StatelessWidget {
  const ForsaScreen(this.forsa, {super.key});

  final Forsa forsa;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: Text(forsa.section)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                children: [
                  Text(forsa.when, style: TextStyle(color: c.muted)),
                  Text(
                    forsa.title,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SoftCard(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      forsa.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: kReadFont,
                        fontSize: 27,
                        height: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    forsa.reference,
                    style: TextStyle(fontSize: 14, color: c.muted),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () {
                          Insider.instance.count('share');
                          Native.share(forsa.shareText);
                        },
                        child: const Text('ابعتها لصاحبك'),
                      ),
                      TextButton(
                        onPressed: () async {
                          Insider.instance.count('share_picture');
                          Native.shareImage(await forsaPicture(forsa));
                        },
                        child: const Text('صورة'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => TrackScreen(
                              'feedback',
                              child: FeedbackScreen(
                                initial: 'غلط في «${forsa.title}»: ',
                              ),
                            ),
                          ),
                        ),
                        child: const Text('بلّغ عن غلط'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: ValueListenableBuilder(
                valueListenable: Store.revision,
                builder: (context, _, _) {
                  final done = Store.instance.doneToday.contains(forsa.id);
                  return FilledButton(
                    onPressed: () => markDone(forsa),
                    child: Text(done ? 'اتحسبت النهارده ✓' : 'عملتها'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row that opens one opportunity.
class ForsaTile extends StatelessWidget {
  const ForsaTile(this.forsa, {super.key});

  final Forsa forsa;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final done = Store.instance.doneToday.contains(forsa.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        onTap: () => openForsa(context, forsa),
        padding: const EdgeInsetsDirectional.fromSTEB(
          16,
          8,
          4,
          8,
        ).resolve(TextDirection.rtl),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    forsa.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    forsa.when,
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: done ? 'شيل العلامة' : 'عملتها',
              onPressed: () => markDone(forsa),
              icon: Icon(
                done ? Icons.check_circle : Icons.circle_outlined,
                color: done ? c.accent : c.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
