import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/niyyat.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'about_screen.dart';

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
              OutlinedButton.icon(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const _AddNiyya(),
                ),
                icon: const Icon(Icons.add),
                label: const Text('اكتب نية بتاعتك'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
                ),
                child: const Text('عرّفنا عليك (لو تحب)'),
              ),
              const SizedBox(height: 8),
              _title('في الشغل'),
              Text(
                'دوس على اللي في نيتك، واحدة أو أكتر، وهنفكرك بيها.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
              const SizedBox(height: 8),
              ..._mine(context, 'work'),
              if (own != null) _card(context, own, pick: true),
              for (final n in store.readyWorkNiyyat)
                _card(context, n, pick: true),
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
              _title('وانت نازل'),
              ..._mine(context, 'out'),
              for (final n in outNiyyat) _card(context, n, pick: true),
              if (_mine(context, 'other').isNotEmpty) _title('حاجة تانية'),
              ..._mine(context, 'other'),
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

  /// The person's own intentions for one occasion.
  List<Widget> _mine(BuildContext context, String occasion) {
    final all = Store.instance.ownNiyyat;
    return [
      for (final raw in all)
        if (OwnNiyya.parse(raw).occasion == occasion)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SoftCard(
              color: context.colors.soft,
              padding: const EdgeInsets.fromLTRB(4, 6, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      OwnNiyya.parse(raw).text,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'امسحها',
                    onPressed: () => Store.instance.ownNiyyat = [
                      ...all.where((r) => r != raw),
                    ],
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ),
    ];
  }

  void _toggle(String text) {
    final store = Store.instance;
    final mine = store.myNiyyat;
    store.myNiyyat = mine.contains(text)
        ? [...mine.where((t) => t != text)]
        : [...mine, text];
  }

  Widget _card(BuildContext context, Niyya n, {bool pick = false}) {
    final c = context.colors;
    final mine = pick && Store.instance.myNiyyat.contains(n.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        color: mine ? c.soft : null,
        onTap: pick ? () => _toggle(n.text) : null,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mine)
              Text(
                '✓ دي نيتي',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: c.accent,
                ),
              ),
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

/// Free text, and what it is for.
class _AddNiyya extends StatefulWidget {
  const _AddNiyya();

  @override
  State<_AddNiyya> createState() => _AddNiyyaState();
}

class _AddNiyyaState extends State<_AddNiyya> {
  final _text = TextEditingController();
  String _occasion = 'work';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    Store.instance.ownNiyyat = [
      ...Store.instance.ownNiyyat,
      OwnNiyya(text, _occasion).encode(),
    ];
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      16,
      20,
      16,
      16 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _text,
            autofocus: true,
            maxLength: 120,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: const InputDecoration(hintText: 'نيتي إني…'),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final (key, label) in occasions)
                ChoiceChip(
                  label: Text(label),
                  selected: _occasion == key,
                  onSelected: (_) => setState(() => _occasion = key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text('احفظها')),
        ],
      ),
    ),
  );
}
