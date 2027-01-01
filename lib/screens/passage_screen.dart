import 'package:flutter/material.dart';

import '../services/content.dart';
import '../services/digits.dart';
import '../services/insider.dart';
import '../services/platform.dart';
import '../services/share_image.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';

/// What a tapped reminder said. A tap on the card opens the rest.
class PassageScreen extends StatefulWidget {
  const PassageScreen(this.passage, {super.key});

  final Passage passage;

  @override
  State<PassageScreen> createState() => _PassageScreenState();
}

class _PassageScreenState extends State<PassageScreen> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = widget.passage;
    TextStyle read(double size) => TextStyle(
      fontFamily: kReadFont,
      fontSize: size,
      height: 1.9,
      color: c.onHero,
    );
    final small = TextStyle(fontSize: 13, color: c.onHero);
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SoftCard(
              radius: 24,
              color: c.hero,
              padding: const EdgeInsets.all(20),
              onTap: p.more.isEmpty
                  ? null
                  : () => setState(() => _open = !_open),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    p.title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: c.onHero,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (p.who.isNotEmpty) Text('${p.who}:', style: small),
                  Text(p.text, style: read(24)),
                  if (p.ref.isNotEmpty) Text(ar(p.ref), style: small),
                  if (_open)
                    for (final (head, body) in p.more) ...[
                      const SizedBox(height: 16),
                      Text(
                        head,
                        style: TextStyle(fontSize: 14, color: c.accent),
                      ),
                      Text(ar(body), style: read(20)),
                    ],
                  if (p.more.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      _open ? 'أقل' : 'التفاصيل',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: c.accent),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                Insider.instance.count('share_picture');
                Native.shareImage(await passagePicture(p));
              },
              child: const Text('ابعتها صورة'),
            ),
            TextButton(
              onPressed: () {
                Insider.instance.count('share');
                Native.share(p.shareText);
              },
              child: const Text('ابعتها كلام'),
            ),
          ],
        ),
      ),
    );
  }
}
