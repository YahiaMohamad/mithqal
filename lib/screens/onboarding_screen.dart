import 'package:flutter/material.dart';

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

/// Two steps, shown once: what the app is, then what to keep up.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.all, required this.onDone});

  final List<Forsa> all;
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _choosing = false;
  final _chosen = <String>{};

  void _finish() {
    Store.instance
      ..habits = [
        for (final title in _chosen)
          widget.all.firstWhere((f) => f.title == title).id,
      ]
      ..onboarded = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: _choosing ? _choose(c) : _welcome(c),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: FilledButton(
                onPressed: _choosing
                    ? _finish
                    : () => setState(() => _choosing = true),
                child: Text(_choosing ? 'يلا نبدأ' : 'التالي'),
              ),
            ),
            TextButton(onPressed: _finish, child: const Text('تخطّى')),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _welcome(AppColors c) => Column(
    children: [
      const Wordmark(size: 110),
      const SizedBox(height: 12),
      const NameVerse(size: 24),
      const SizedBox(height: 32),
      Text(
        'فرص أجر على حسب وقتك وحالك، وكل واحدة معاها حديثها ومصدره. من غير نت ومن غير إعلانات.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, height: 1.8, color: c.muted),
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
