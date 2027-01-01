import 'package:flutter/material.dart';

import '../services/content.dart';
import '../services/forsa.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';

const habitChoices = [
  'الفجر والعشاء في جماعة',
  'الوتر',
  'صلاة الضحى',
  'السنن الرواتب',
  'اقرأ ورد قرآن',
  'صيام الاثنين والخميس',
  'سيد الاستغفار',
  'صلة الرحم',
];

/// Raised when there is something new to introduce: those who already use the
/// app see the pages once more, without being asked anything.
const introVersion = 2;

const _lead = 'فرص أجر على حسب وقتك وحالك، ومن غير إعلانات.';

/// The remote words for the [i]th part, or those written here.
(String, String) _said(int i, String title, String text) {
  final all = Content.current?.intro ?? const [];
  return i < all.length ? all[i] : (title, text);
}

const _pages = [
  (
    Icons.wb_twilight_rounded,
    'دلوقتي',
    'فرصة أجر تناسب وقتك، بحديثها ومصدره. اسحب الكارت على الجنب تشوف غيرها، '
        'ودوس «عملتها» تتحسب ذرّة في أسبوعك.',
  ),
  (
    Icons.explore_outlined,
    'المواقف والفضائل',
    'داخل على إيه؟ خارج من البيت، نازل الشغل، تعبان… لكل موقف فرصه. '
        'وكل الفضائل مرتبة وتقدر تدوّر فيها.',
  ),
  (
    Icons.notifications_none_rounded,
    'نفكرك في وقتها',
    'مع الأذان، وقبل الفجر، ويوم الجمعة. دوس على الإشعار يفتح لك الحديث كامل.',
  ),
  (
    Icons.mosque_outlined,
    'ظبّطه على يومك',
    'عرّفه من «الإعدادات» بيتك ومسجدك ومواعيدك، والتذكير يجيلك في وقته ومكانه. '
        'واللي مش عايزه اقفله.',
  ),
];

/// Shown once on first opening, and again from the settings.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onDone,
    this.all,
    this.again = false,
  });

  /// Given on the first opening only, to choose what to keep up.
  final List<Forsa>? all;

  /// True when only explaining: the name is not introduced again at the end.
  final bool again;
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _at = 0;
  final _chosen = <String>{};

  int get _count => _pages.length + 1 + (widget.all == null ? 0 : 1);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    final all = widget.all;
    if (all != null) {
      Store.instance
        ..habits = [
          for (final title in _chosen)
            all.firstWhere((f) => f.title == title).id,
        ]
        ..onboarded = true;
    }
    Store.instance.intro = introVersion;
    widget.onDone();
  }

  void _go(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final last = _at == _count - 1;
    return Scaffold(
      appBar: widget.again ? AppBar() : null,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _at = i),
                children: [
                  for (final page in [
                    _welcome(c),
                    for (final (i, (icon, title, text)) in _pages.indexed)
                      _page(c, icon, _said(i + 1, title, text)),
                    if (widget.all != null) _choose(c),
                  ])
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child: page,
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _count; i++)
                  Container(
                    width: i == _at ? 20 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _at ? c.accent : c.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: last ? _finish : () => _go(_at + 1),
                child: Text(last ? 'يلا نبدأ' : 'التالي'),
              ),
            ),
            Visibility.maintain(
              visible: !last,
              child: TextButton(
                onPressed: last ? null : _finish,
                child: const Text('تخطّي'),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _welcome(AppColors c) => Column(
    children: [
      const Wordmark(size: 100),
      const SizedBox(height: 16),
      const NameVerse(size: 24),
      const SizedBox(height: 28),
      Text(
        _said(0, '', _lead).$2,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, height: 1.8, color: c.muted),
      ),
    ],
  );

  Widget _page(AppColors c, IconData icon, (String, String) words) => Column(
    children: [
      CircleAvatar(
        radius: 56,
        backgroundColor: c.soft,
        child: Icon(icon, size: 56, color: c.accent),
      ),
      const SizedBox(height: 28),
      Text(
        words.$1,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      Text(
        words.$2,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 17, height: 1.8, color: c.muted),
      ),
    ],
  );

  Widget _choose(AppColors c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'إيه اللي نفسك تواظب عليه؟',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 6),
      Text('اختار لحد ٣.', style: TextStyle(fontSize: 15, color: c.muted)),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final title in habitChoices)
            FilterChip(
              label: Text(title),
              selected: _chosen.contains(title),
              onSelected: (on) => setState(() {
                if (!on) {
                  _chosen.remove(title);
                } else if (_chosen.length < 3) {
                  _chosen.add(title);
                }
              }),
            ),
        ],
      ),
    ],
  );
}
