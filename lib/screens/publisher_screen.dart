import 'package:flutter/material.dart';

import '../services/account.dart';
import '../services/catalog.dart';
import '../services/family.dart';
import '../services/insider.dart';
import '../services/platform.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import '../widgets/catalog_image.dart';
import 'feedback_screen.dart';

/// «عن الناشر»: who makes the app, and our other apps.
class PublisherScreen extends StatefulWidget {
  const PublisherScreen({super.key});

  @override
  State<PublisherScreen> createState() => _PublisherScreenState();
}

class _PublisherScreenState extends State<PublisherScreen>
    with WidgetsBindingObserver {
  Catalog? _catalog;
  Map<String, int> _installed = {};
  Map<String, FamilyRelease> _latest = {};
  final _installer = FamilyInstaller.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Account.instance.addListener(_refresh);
    _installer.addListener(_refresh);
    _load();
    _loadVersions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Account.instance.removeListener(_refresh);
    _installer.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // An app may have been installed while we were away.
    if (state == AppLifecycleState.resumed) {
      _checkInstalled();
      _loadVersions();
    }
  }

  Future<void> _loadVersions() async {
    final saved = await FamilyRelease.local();
    if (mounted) setState(() => _latest = saved);
    final fresh = await FamilyRelease.refresh();
    if (fresh != null && mounted) setState(() => _latest = fresh);
  }

  Future<void> _load() async {
    await _show(await CatalogRepo.local());
    await _show(await CatalogRepo.refresh());
  }

  Future<void> _show(Catalog? catalog) async {
    if (catalog == null || !mounted) return;
    setState(() => _catalog = catalog);
    await _checkInstalled();
  }

  Future<void> _checkInstalled() async {
    final found = <String, int>{};
    for (final app in _catalog?.apps ?? const <FamilyApp>[]) {
      final version = await Native.appVersion(app.id);
      if (version != null) found[app.id] = version;
    }
    if (mounted) setState(() => _installed = found);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final catalog = _catalog;
    final account = Account.instance;
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('عن الناشر')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            if (catalog != null) ...[
              Text(
                catalog.publisher,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                catalog.about,
                style: const TextStyle(fontSize: 16, height: 1.8),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        TrackScreen('feedback', child: const FeedbackScreen()),
                  ),
                ),
                child: const Text('ابعت رأيك أو مشكلة'),
              ),
              const SizedBox(height: 8),
              Text(
                'بنعدّ أرقام استخدام ونوع الموبايل من غير أسماء ولا محتوى، عشان نحسّن التطبيق.',
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
              if (account.ready) _account(c, account),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                child: Text(
                  'تطبيقاتنا التانية',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.muted,
                  ),
                ),
              ),
              for (final app in catalog.apps) _card(c, app),
            ],
            const SizedBox(height: 24),
            const Center(child: Wordmark(size: 48)),
            const SizedBox(height: 8),
            const NameVerse(),
            const SizedBox(height: 12),
            Text(
              'الفرص كلها شغالة من غير نت، ومن غير إعلانات.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _account(AppColors c, Account account) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  account.signedIn ? account.email : 'انت مش داخل بحساب',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
              TextButton(
                onPressed: account.busy
                    ? null
                    : account.signedIn
                    ? account.signOut
                    : account.signIn,
                child: Text(account.signedIn ? 'اخرج' : 'ادخل بجوجل'),
              ),
            ],
          ),
          if (account.error != null)
            Text(
              account.error!,
              style: TextStyle(fontSize: 13, color: c.error),
            ),
        ],
      ),
    ),
  );

  Widget _card(AppColors c, FamilyApp app) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CatalogImage(app.icon, width: 52, height: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        app.tagline,
                        style: TextStyle(fontSize: 13, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              app.description,
              style: const TextStyle(fontSize: 15, height: 1.7),
            ),
            if (app.screenshots.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SizedBox(
                  height: 260,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: app.screenshots.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: CatalogImage(app.screenshots[i], height: 260),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            ..._action(c, app),
          ],
        ),
      ),
    );
  }

  /// «نزّل», «حدّث» or «افتح», with the download on the card itself.
  List<Widget> _action(AppColors c, FamilyApp app) {
    final latest = _latest[app.id];
    final action = cardAction(_installed[app.id], latest);
    final progress = _installer.progress(app.id);
    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(46),
    );
    if (progress != null) {
      return [
        LinearProgressIndicator(value: progress),
        const SizedBox(height: 8),
        FilledButton(
          style: style,
          onPressed: null,
          child: Text('بينزّل… ${(progress * 100).floor()}٪'),
        ),
      ];
    }
    return [
      if (_installer.failed(app.id))
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            'التنزيل ماكملش. جرّب تاني',
            style: TextStyle(fontSize: 13, color: c.error),
          ),
        ),
      FilledButton(
        style: style,
        onPressed: () {
          Insider.instance.count('family_tap');
          if (action != CardAction.open && latest != null) {
            _installer.start(app.id, latest);
          } else {
            Native.openApp(app.id, app.apk);
          }
        },
        child: Text(switch (action) {
          CardAction.download => 'نزّل',
          CardAction.update => 'حدّث',
          CardAction.open => 'افتح',
        }),
      ),
      if (action == CardAction.update)
        TextButton(
          onPressed: () => Native.openApp(app.id, app.apk),
          child: const Text('افتح'),
        ),
    ];
  }
}
