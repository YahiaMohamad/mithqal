import 'package:flutter/material.dart';

import '../screens/publisher_screen.dart';
import '../services/catalog.dart';
import '../services/content.dart';
import '../services/digits.dart';
import '../services/forsa.dart';
import '../services/insider.dart';
import '../services/platform.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import 'brand.dart';
import 'catalog_image.dart';

/// This week, a column a day with a seed for each deed. An empty day is only
/// empty.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key, required this.all});

  final List<Forsa> all;

  static const _days = [
    'السبت', 'الأحد', 'الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', //
  ];
  static const _most = 6;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final store = Store.instance;
    final today = dayOf(clock());
    final back = (today.weekday - DateTime.saturday) % 7;
    final week = [
      for (var i = 0; i < 7; i++)
        store.doneOn(
          DateTime.utc(today.year, today.month, today.day - back + i),
        ),
    ];
    final total = week.fold(0, (n, d) => n + d.length);
    return SoftCard(
      color: c.soft,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'أسبوعك',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text('ذرّات الأسبوع: ${ar(total)}'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _day(context, i, week[i], i == back)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            store.streak > 1
                ? 'أيام ورا بعض: ${ar(store.streak)} · دوس على اليوم تشوف'
                : 'دوس على اليوم تشوف عملت فيه إيه',
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
        ],
      ),
    );
  }

  Widget _day(BuildContext context, int i, Set<String> done, bool today) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '${_days[i]}، ${ar(done.length)}',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: done.isEmpty ? null : () => _open(context, i, done),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: today ? c.accent : Colors.transparent),
          ),
          child: Column(
            children: [
              if (done.length > _most)
                Text(
                  '+${ar(done.length - _most)}',
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              for (var k = 0; k < done.length && k < _most; k++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Transform.rotate(
                    angle: .785398,
                    child: Container(width: 9, height: 9, color: c.accent),
                  ),
                ),
              if (done.isEmpty) Container(width: 9, height: 2, color: c.line),
              const SizedBox(height: 4),
              FittedBox(
                child: Text(
                  _days[i],
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, int i, Set<String> done) {
    final titles = [
      for (final f in all)
        if (done.contains(f.id)) f.title,
    ];
    final after = done.where((id) => id.startsWith('after:')).length;
    final rest = done.length - titles.length - after;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Text(
              _days[i],
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            for (final t in [
              ...titles,
              if (after > 0) 'أذكار بعد الصلاة: ${ar(after)}',
              if (rest > 0) 'أعمال تانية: ${ar(rest)}',
            ])
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(t, style: const TextStyle(fontSize: 17)),
              ),
          ],
        ),
      ),
    );
  }
}

/// The name and where it comes from, then our other apps: lit when installed.
class HomeFooter extends StatefulWidget {
  const HomeFooter({super.key});

  @override
  State<HomeFooter> createState() => _HomeFooterState();
}

class _HomeFooterState extends State<HomeFooter> with WidgetsBindingObserver {
  List<FamilyApp> _apps = const [];
  Set<String> _installed = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final apps = (await CatalogRepo.local())?.apps ?? const <FamilyApp>[];
    final found = <String>{};
    for (final app in apps) {
      if (await Native.appVersion(app.id) != null) found.add(app.id);
    }
    if (mounted) {
      setState(() {
        _apps = apps;
        _installed = found;
      });
    }
  }

  void _publisher(String title, [String? focus]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TrackScreen(
        'publisher',
        child: PublisherScreen(title: title, focus: focus),
      ),
    ),
  );

  String get _line {
    final said = Content.current?.footer ?? '';
    return said.isEmpty ? 'فلا تحقرنّ عملًا صغيرًا' : said;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        children: [
          const Wordmark(size: 44),
          const SizedBox(height: 8),
          const NameVerse(),
          Text(_line, style: TextStyle(fontSize: 13, color: c.muted)),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final app in _apps) Expanded(child: _app(c, app))],
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => _publisher('عن الناشر'),
            child: const Text('عن الناشر'),
          ),
        ],
      ),
    );
  }

  Widget _app(AppColors c, FamilyApp app) {
    final on = _installed.contains(app.id);
    Widget icon = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CatalogImage(app.icon, width: 48, height: 48),
    );
    if (!on) {
      icon = Opacity(
        opacity: .4,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            .33, .33, .33, 0, 0, //
            .33, .33, .33, 0, 0,
            .33, .33, .33, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: icon,
        ),
      );
    }
    return Semantics(
      button: true,
      label: '${app.name}، ${on ? 'متثبّت' : 'مش متثبّت'}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Insider.instance.count('family_tap');
          if (on) {
            Native.openApp(app.id, app.apk);
          } else {
            _publisher('تطبيقاتنا', app.id);
          }
        },
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                icon,
                if (!on)
                  PositionedDirectional(
                    end: -6,
                    bottom: -6,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: c.accent,
                      child: Icon(
                        Icons.download_rounded,
                        size: 14,
                        color: c.onAccent,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(app.name, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
