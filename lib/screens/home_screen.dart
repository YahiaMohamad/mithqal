import 'package:flutter/material.dart';

import '../services/forsa.dart';
import '../services/insider.dart';
import '../services/niyyat.dart';
import '../services/nudges.dart';
import '../services/store.dart';
import '../services/updater.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'forsa_screen.dart';
import 'habits_screen.dart';
import 'about_screen.dart';
import 'niyyat_screen.dart';
import 'prayer_screen.dart';
import 'publisher_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.all});

  final List<Forsa> all;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Updater.instance.check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The hour, and so what suits it, may have changed.
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      Updater.instance.check();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: Store.revision,
          builder: (context, _, _) => switch (_tab) {
            0 => _now(context),
            1 => _situations(context),
            2 => PrayerView(all: widget.all),
            _ => _library(context),
          },
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          Insider.instance.count('tab_$i');
          setState(() => _tab = i);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wb_twilight), label: 'دلوقتي'),
          NavigationDestination(
            icon: Icon(Icons.directions_walk),
            label: 'داخل على إيه؟',
          ),
          NavigationDestination(
            icon: Icon(Icons.mosque_outlined),
            label: 'بعد الصلاة',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_stories_outlined),
            label: 'الفضائل',
          ),
        ],
      ),
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: context.colors.muted,
      ),
    ),
  );

  Widget _now(BuildContext context) {
    final c = context.colors;
    final store = Store.instance;
    final done = store.doneToday;
    final (fajr, asr) = fajrAndAsr(clock(), store.prayerAt);
    final picks = pickNow(widget.all, clock(), done, fajr: fajr, asr: asr);
    final niyya = todayNiyya(
      store.myNiyyat,
      store.ownNiyyat,
      work: store.readyWorkNiyyat,
    );
    final top = picks.first;
    final habits = [
      for (final id in store.habits) ...widget.all.where((f) => f.id == id),
    ];
    final atoms = store.monthAtoms;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            const Wordmark(size: 40),
            const Spacer(),
            IconButton(
              tooltip: 'تذكيراتي',
              onPressed: () => _openHabits(context),
              icon: const Icon(Icons.notifications_none),
            ),
            IconButton(
              tooltip: 'عن الناشر',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const TrackScreen('publisher', child: PublisherScreen()),
                ),
              ),
              icon: const Icon(Icons.info_outline),
            ),
          ],
        ),
        const _UpdateBanner(),
        const SizedBox(height: 8),
        SoftCard(
          radius: 24,
          color: c.hero,
          onTap: () => openForsa(context, top),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'فرصتك دلوقتي',
                style: TextStyle(fontSize: 13, color: c.accent),
              ),
              Text(
                top.title,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: c.onHero,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                top.text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: kReadFont,
                  fontSize: 22,
                  height: 1.9,
                  color: c.onHero,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                top.reference,
                style: TextStyle(fontSize: 13, color: c.onHero),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                ),
                onPressed: () => markDone(top),
                child: Text(done.contains(top.id) ? 'اتحسبت ✓' : 'عملتها'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SoftCard(
          color: c.soft,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const TrackScreen('niyya', child: NiyyatScreen()),
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                niyya == null ? 'نيتك في الشغل إيه؟' : 'جدد نيتك في الشغل',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
              Text(
                niyya?.text ?? 'دوس واختارها بنفسك',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        ..._setup(context),
        if (picks.length > 1) _heading('وكمان في الوقت ده'),
        for (final f in picks.skip(1).take(3)) ForsaTile(f),
        if (habits.isNotEmpty) _heading('اللي بتواظب عليه'),
        for (final f in habits) ForsaTile(f),
        const SizedBox(height: 8),
        SoftCard(
          color: c.soft,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text('أيام ورا بعض: ${store.streak}')),
                  Text('ذرّات الشهر: $atoms'),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (var i = 0; i < 30; i++)
                    Transform.rotate(
                      angle: .785398,
                      child: Container(
                        width: 9,
                        height: 9,
                        color: i < atoms ? c.accent : c.line,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openHabits(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const TrackScreen('habits', child: HabitsScreen()),
    ),
  );

  /// One offer at a time, and it goes away for three days if refused.
  List<Widget> _setup(BuildContext context) {
    final store = Store.instance;
    if (clock().millisecondsSinceEpoch < store.setupHiddenUntil) return [];
    final about = !store.aboutDone;
    void open() => about
        ? Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AboutScreen()))
        : _openHabits(context);
    final (title, under) = about
        ? ('عرّفنا عليك، لو تحب', 'عشان مانقولكش كلام مش بتاعك.')
        : !store.hasPlace
        ? ('عرّفنا البيت والمسجد', 'ونفكرك بالدعاء وانت خارج، وبالصلاة.')
        : store.sleepAt == null
        ? ('بتنام امتى؟', 'وكل ليلة حاجة خفيفة بفضلها.')
        : store.workAt == null
        ? ('بتبدأ شغلك امتى؟', 'ونفكرك تجدد نيتك.')
        : ('', '');
    if (title.isEmpty) return [];
    return [
      const SizedBox(height: 10),
      SoftCard(
        onTap: open,
        padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text(
              under,
              style: TextStyle(fontSize: 13, color: context.colors.muted),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => store.setupHiddenUntil = clock()
                      .add(const Duration(days: 3))
                      .millisecondsSinceEpoch,
                  child: const Text('مش دلوقتي'),
                ),
                TextButton(onPressed: open, child: const Text('يلا')),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _situations(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const Text(
          'داخل على إيه؟',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (name, under, titles) in situations)
                SizedBox(
                  width: (box.maxWidth - 10) / 2,
                  child: SoftCard(
                    onTap: () => _openSituation(context, name, titles),
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 8,
                    ),
                    child: Column(
                      children: [
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          under,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _openSituation(BuildContext context, String name, List<String> titles) {
    final list = [
      for (final t in titles) widget.all.firstWhere((f) => f.title == t),
    ];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TrackScreen(
          'situation',
          child: Scaffold(
            appBar: AppBar(titleSpacing: 0, title: Text(name)),
            body: ValueListenableBuilder(
              valueListenable: Store.revision,
              builder: (context, _, _) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ..._intention(context, name),
                  for (final f in list) ForsaTile(f),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// On the way out of the house or to work, the intention comes first.
  List<Widget> _intention(BuildContext context, String situation) {
    final occasion = switch (situation) {
      'خارج من البيت' => 'out',
      'نازل الشغل' => 'work',
      _ => null,
    };
    if (occasion == null) return const [];
    final store = Store.instance;
    final niyya = todayNiyya(
      store.myNiyyat,
      store.ownNiyyat,
      occasion: occasion,
      work: store.readyWorkNiyyat,
    );
    return [
      SoftCard(
        color: context.colors.soft,
        padding: const EdgeInsets.all(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const TrackScreen('niyya', child: NiyyatScreen()),
          ),
        ),
        child: Text(
          niyya == null ? 'اختار نيتك قبل ما تنزل' : 'نيتك: ${niyya.text}',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 10),
    ];
  }

  Widget _library(BuildContext context) {
    final q = plain(_query);
    final found = widget.all
        .where((f) => plain('${f.title} ${f.text} ${f.when}').contains(q))
        .toList();
    final sections = {for (final f in found) f.section};
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextFormField(
            initialValue: _query,
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'دوّر في الفضائل',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              for (final s in sections) ...[
                _heading(s),
                for (final f in found.where((f) => f.section == s))
                  ForsaTile(f),
              ],
              if (found.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('مفيش حاجة بالكلمة دي.'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Arabic without harakat and with one alef, so search is forgiving.
String plain(String s) => s
    .replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .trim();

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Updater.instance,
    builder: (context, _) {
      final u = Updater.instance;
      final (text, action, run) = switch (u.phase) {
        UpdatePhase.none => ('', '', null),
        UpdatePhase.available => ('فيه تحديث جديد', 'حدّث', u.download),
        UpdatePhase.downloading => (
          'بننزّل التحديث ${(u.progress * 100).round()}%',
          '',
          null,
        ),
        UpdatePhase.ready => ('التحديث جاهز', 'ثبّت', u.install),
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
