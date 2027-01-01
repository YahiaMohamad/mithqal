import 'dart:async';

import 'package:flutter/material.dart';

import '../services/content.dart';
import '../services/forsa.dart';
import '../services/insider.dart';
import '../services/moment.dart';
import '../services/niyyat.dart';
import '../services/nudges.dart';
import '../services/occasions.dart';
import '../services/platform.dart';
import '../services/store.dart';
import '../services/updater.dart';
import '../widgets/home_footer.dart';
import '../widgets/update_banner.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'forsa_screen.dart';
import 'habits_screen.dart';
import 'reminders_sheet.dart';
import 'niyyat_screen.dart';
import 'prayer_screen.dart';
import '../widgets/top_bar.dart';
import '../services/khushu.dart';
import 'khushu_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.all});

  final List<Forsa> all;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _tab = 0;
  String _query = '';
  bool _inMosque = false;

  /// How far the card was swiped, and which way it last went.
  int _at = 0, _way = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Updater.instance.check();
    _opened();
  }

  /// A new offer each opening, and where we are may have changed.
  Future<void> _opened() async {
    Store.instance.nextTurn();
    // The reminders start on, so Android has to be asked for them once.
    if (!Store.instance.askedNotifications) {
      Store.instance.askedNotifications = true;
      await Native.requestNotifications();
    }
    await endOldOpeners();
    final inside = await Native.inside();
    if (mounted) setState(() => _inMosque = inside.contains('mosque'));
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
      _opened();
      Updater.instance.check();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;
    // Each tab is kept, so it is found again where it was left.
    final pages = ValueListenableBuilder(
      valueListenable: Store.revision,
      builder: (context, _, _) => IndexedStack(
        index: _tab,
        children: [_now(context), _situations(context), _library(context)],
      ),
    );
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: switch (_tab) {
            0 => const Wordmark(size: 32),
            1 => const Text('داخل على إيه؟'),
            _ => const Text('الفضائل'),
          },
          actions: [
            const FeedbackButton(),
            IconButton(
              tooltip: 'الإعدادات',
              onPressed: () => _openHabits(context),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: !wide
              ? pages
              : Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _tab,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: _go,
                      destinations: [
                        for (final (icon, selected, label) in _tabs)
                          NavigationRailDestination(
                            icon: Icon(icon),
                            selectedIcon: Icon(selected),
                            label: Text(label),
                          ),
                      ],
                    ),
                    Expanded(child: pages),
                  ],
                ),
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: _go,
                destinations: [
                  for (final (icon, selected, label) in _tabs)
                    NavigationDestination(
                      icon: Icon(icon),
                      selectedIcon: Icon(selected),
                      label: label,
                    ),
                ],
              ),
      ),
    );
  }

  static const _tabs = [
    (Icons.wb_twilight_outlined, Icons.wb_twilight, 'دلوقتي'),
    (Icons.explore_outlined, Icons.explore, 'المواقف'),
    (Icons.auto_stories_outlined, Icons.auto_stories, 'الفضائل'),
  ];

  void _go(int i) {
    Insider.instance.count('tab_$i');
    setState(() => _tab = i);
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

  /// The day's five, for the person's own eyes: a mark stops that prayer's
  /// last call.
  Widget _salatRow(BuildContext context, DateTime now) {
    final store = Store.instance;
    // Before dawn it is still last night's isha that may be unmarked.
    final early = now.isBefore(adhansOn(now, store.prayerAt)[0]);
    final day = early ? DateTime(now.year, now.month, now.day - 1) : now;
    final prayed = store.prayed(day);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        color: context.colors.soft,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('صلاتك اليوم'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (var p = 0; p < 5; p++)
                  FilterChip(
                    showCheckmark: false,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    label: Text(prayerNames[p]),
                    selected: prayed.contains(p),
                    onSelected: (_) => store.togglePrayed(day, p),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _now(BuildContext context) {
    final c = context.colors;
    final store = Store.instance;
    final done = store.doneToday;
    final now = clock();
    final moment = momentAt(
      now,
      adhansOn(now, store.prayerAt),
      iqamaAfter,
      inMosque: _inMosque,
    );
    // Only what was approved for this part of the day.
    final adhans = adhansOn(now, store.prayerAt);
    final slots = slotsAt(
      now,
      adhans,
      anchorOn(now, store.prayerAt, 'sunrise'),
      iqamaAfter,
    );
    final times = Content.current?.times ?? const <String, String>{};
    final timely = [
      for (final f in widget.all)
        if (slots.any((s) => (times[f.title] ?? '').contains(s))) f,
    ];
    final picks = timely.isEmpty ? pickNow(widget.all, now, done) : timely;
    // The moment's own first; otherwise take turns among what suits the hour.
    final due = [
      for (final t in moment.titles) widget.all.firstWhere((f) => f.title == t),
    ].where((f) => !done.contains(f.id));
    final open = picks.where((f) => !done.contains(f.id)).toList();
    final first =
        due.firstOrNull ??
        (open.isEmpty ? picks.first : open[store.turn % open.length]);
    // What the card swipes through: the moment's, then the hour's.
    final line = <String, Forsa>{
      for (final f in [first, ...due, ...open]) f.id: f,
    }.values.toList();
    final top = line[_at % line.length];
    final habits = [
      for (final id in store.habits) ...widget.all.where((f) => f.id == id),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const UpdateBanner(),
        const SizedBox(height: 8),
        GestureDetector(
          // As pages turn in Arabic: to the right for the next.
          onHorizontalDragEnd: (d) {
            final speed = d.primaryVelocity ?? 0;
            if (speed == 0) return;
            setState(() {
              _way = speed > 0 ? 1 : -1;
              _at += _way;
            });
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, a) => SlideTransition(
                position: Tween(
                  begin: Offset(
                    (child.key == ValueKey(top.id) ? -1.0 : 1.0) * _way,
                    0,
                  ),
                  end: Offset.zero,
                ).animate(a),
                child: child,
              ),
              child: SoftCard(
                key: ValueKey(top.id),
                radius: 24,
                color: c.hero,
                onTap: () => openForsa(context, top),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      moment.label.isEmpty
                          ? 'فرصتك دلوقتي'
                          : 'فرصتك دلوقتي · ${moment.label}',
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
                      child: Text(
                        done.contains(top.id) ? 'اتحسبت ✓' : 'عملتها',
                      ),
                    ),
                    if (moment.adhkar case final time?
                        when top.id == _adhkar(time).id)
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: c.onHero),
                        onPressed: _openTumaanina,
                        child: const Text('افتح تطبيق طمأنينة'),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'اسحب على الجنب لغيرها',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.onHero.withValues(alpha: .7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (moment.prayed case final prayed?
            when !done.contains('after:$prayed')) ...[
          _afterPrayerCard(context, prayed),
          const SizedBox(height: 10),
        ],
        if (moment.adhkar case final time?
            when !done.contains(_adhkar(time).id) &&
                top.id != _adhkar(time).id) ...[
          _adhkarCard(context, time),
          const SizedBox(height: 10),
        ],
        if (store.nudge('salat')) _salatRow(context, now),
        if (_atPrayer(now)) _khushuCard(context),
        // Only on the days worked; the way to them every day is in «المواقف».
        if (store.workDays.contains(dayOf(now).weekday)) const _NiyyaCard(),
        if (kinOfWeek(store.kin, now) case final kin?) _kinCard(context, kin),
        ..._setup(context),
        if (picks.length > 1) _heading('وكمان في الوقت ده'),
        for (final f in picks.where((f) => f.id != top.id).take(3))
          ForsaTile(f),
        if (habits.isNotEmpty) _heading('اللي بتواظب عليه'),
        for (final f in habits) ForsaTile(f),
        const SizedBox(height: 8),
        WeekCard(all: widget.all),
        const HomeFooter(),
      ],
    );
  }

  /// From a quarter hour before the adhan until the iqama.
  bool _atPrayer(DateTime now) {
    final adhans = adhansOn(now, Store.instance.prayerAt);
    for (var p = 0; p < 5; p++) {
      if (now.isAfter(adhans[p].subtract(const Duration(minutes: 15))) &&
          now.isBefore(adhans[p].add(Duration(minutes: iqamaAfter[p])))) {
        return true;
      }
    }
    return false;
  }

  void _openKhushu(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const TrackScreen('khushu', child: KhushuScreen()),
    ),
  );

  Widget _khushuCard(BuildContext context) {
    final steps = khushuNow(Store.instance);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(16),
        onTap: () => _openKhushu(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              steps.isEmpty ? 'عايز تخشع أكتر في صلاتك؟' : 'للصلاة دي',
              style: TextStyle(fontSize: 13, color: context.colors.muted),
            ),
            if (steps.isEmpty)
              const Text(
                'اختار خطوة وابدأ بيها',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            for (final s in steps)
              Text(
                s,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kinCard(BuildContext context, Kin kin) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: SoftCard(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
      onTap: () => _openHabits(context),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'الأسبوع ده اسأل على ${kin.name}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (kin.phone.isNotEmpty)
            IconButton(
              tooltip: 'اتصل',
              icon: const Icon(Icons.call),
              onPressed: () => Native.openUrl('tel:${kin.phone}'),
            ),
        ],
      ),
    ),
  );

  /// Counted right here by whoever knows them; the list is there if wanted.
  Widget _afterPrayerCard(BuildContext context, String prayed) => SoftCard(
    padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
    onTap: () => _openAfterPrayer(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'صليت $prayed؟ أذكار بعد الصلاة',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            TextButton(
              onPressed: () => _openAfterPrayer(context),
              child: const Text('اعرضها'),
            ),
            TextButton(
              onPressed: () {
                Insider.instance.count('forsa_done');
                Store.instance.toggle('after:$prayed');
              },
              child: const Text('قلتها ✓'),
            ),
          ],
        ),
      ],
    ),
  );

  void _openAfterPrayer(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(actions: const [FeedbackButton()]),
        body: SafeArea(child: PrayerView(all: widget.all)),
      ),
    ),
  );

  Forsa _adhkar(String time) => widget.all.firstWhere(
    (f) => f.title == (time == 'morning' ? 'أذكار الصباح' : 'أذكار المساء'),
  );

  void _openTumaanina() {
    Insider.instance.count('family_tap');
    Native.openApp(
      'com.salahpath.app.azkar',
      'https://github.com/YahiaMohamad/azkar/releases/latest',
    );
  }

  Widget _adhkarCard(BuildContext context, String time) => SoftCard(
    padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          time == 'morning' ? 'وقت أذكار الصباح' : 'وقت أذكار المساء',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            TextButton(
              onPressed: _openTumaanina,
              child: const Text('افتح تطبيق طمأنينة'),
            ),
            TextButton(
              onPressed: () => markDone(_adhkar(time)),
              child: const Text('قلتها ✓'),
            ),
          ],
        ),
      ],
    ),
  );

  void _openHabits(BuildContext context, {String? open}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TrackScreen('habits', child: HabitsScreen(open: open)),
        ),
      );

  /// One offer at a time, and it goes away for three days if refused.
  List<Widget> _setup(BuildContext context) {
    final store = Store.instance;
    if (clock().millisecondsSinceEpoch < store.setupHiddenUntil) return [];
    final about = !store.aboutDone;
    void open() {
      if (!about) return _openHabits(context);
      store.aboutDone = true;
      _openHabits(context, open: 'me');
    }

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
              const Text(
                'نياتك',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              Text(
                'اختارها وغيّرها في أي وقت',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: (box.maxWidth - 10) / 2,
                child: SoftCard(
                  color: c.soft,
                  onTap: () => _openAfterPrayer(context),
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 8,
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'خلصت صلاة',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'أذكار بعدها',
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: (box.maxWidth - 10) / 2,
                child: SoftCard(
                  color: c.soft,
                  onTap: () => _openKhushu(context),
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 8,
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'أخشع في صلاتي',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'خطوة خطوة',
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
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
            appBar: AppBar(
              titleSpacing: 0,
              title: Text(name),
              actions: const [FeedbackButton()],
            ),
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

/// The chosen work intentions, one sliding up after the other.
class _NiyyaCard extends StatefulWidget {
  const _NiyyaCard();

  @override
  State<_NiyyaCard> createState() => _NiyyaCardState();
}

class _NiyyaCardState extends State<_NiyyaCard> {
  Timer? _timer;
  int _at = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_mine().length > 1) setState(() => _at++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<String> _mine() {
    final store = Store.instance;
    final ready = [
      ...store.readyWorkNiyyat,
      for (final (key, _, _) in jobNiyyat) ...niyyatOfJob(key),
    ];
    return [
      for (final raw in store.ownNiyyat)
        if (OwnNiyya.parse(raw).occasion == 'work') OwnNiyya.parse(raw).text,
      for (final n in ready)
        if (store.myNiyyat.contains(n.text)) n.text,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mine = _mine();
    final place = Store.instance.student ? 'الدراسة' : 'الشغل';
    final text = mine.isEmpty ? 'دوس واختارها بنفسك' : mine[_at % mine.length];
    return SoftCard(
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
            mine.isEmpty ? 'نيتك في $place إيه؟' : 'جدد نيتك في $place',
            style: TextStyle(fontSize: 13, color: c.muted),
          ),
          ClipRect(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              transitionBuilder: (child, a) => SlideTransition(
                position: Tween(
                  begin: Offset(0, child.key == ValueKey(text) ? 1 : -1),
                  end: Offset.zero,
                ).animate(a),
                child: FadeTransition(opacity: a, child: child),
              ),
              child: SizedBox(
                key: ValueKey(text),
                width: double.infinity,
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Arabic without harakat and with one alef, so search is forgiving.
String plain(String s) => s
    .replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .trim();
