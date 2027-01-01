import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/passage_screen.dart';
import 'screens/signin_screen.dart';
import 'services/account.dart';
import 'services/content.dart';
import 'services/platform.dart';
import 'services/forsa.dart';
import 'services/insider.dart';
import 'services/nudges.dart';
import 'services/store.dart';
import 'services/updater.dart';
import 'theme/app_theme.dart';
import 'widgets/top_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.load();
  try {
    await Insider.instance.init();
  } catch (_) {
    // Counting must never keep the app from opening.
  }
  runApp(const MithqalApp());
}

class MithqalApp extends StatefulWidget {
  const MithqalApp({super.key});

  @override
  State<MithqalApp> createState() => _MithqalAppState();
}

class _MithqalAppState extends State<MithqalApp> with WidgetsBindingObserver {
  List<Forsa>? _all;
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    Updater.instance.listen();
    Updater.instance.onOtherCall = (call) async {
      if (call.method == 'openCard') _open(call.arguments as String?);
    };
    WidgetsBinding.instance.addObserver(this);
    _load();
    Insider.instance.start();
    Store.revision.addListener(_plan);
    _plan();
  }

  /// The card of a tapped reminder, over whatever is showing.
  void _open(String? raw) {
    if (raw == null) return;
    try {
      final passage = Passage.fromJson(
        json.decode(raw) as Map<String, dynamic>,
      );
      Insider.instance.count('card_opened');
      _navigator.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => PassageScreen(passage)),
      );
    } catch (_) {
      // A card from an older plan: opening the app is enough.
    }
  }

  /// Newer words, if any, and the plan rebuilt from them.
  Future<void> _words() async {
    if (await Content.refresh()) await Nudges.sync();
  }

  /// Keeps the reminder plan in step with what the person has chosen.
  void _plan() => Nudges.sync();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Store.revision.removeListener(_plan);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Insider.instance.start();
      _plan();
      _words();
    }
    if (state == AppLifecycleState.paused) Insider.instance.stop();
  }

  Future<void> _load() async {
    await Account.instance.load();
    final all = await Forsa.load();
    await Content.load();
    setState(() => _all = all);
    final card = await Native.takeLaunchCard();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open(card));
    await _words();
  }

  /// Introduction, then the optional sign-in, then home. Each shows once.
  Widget _first(List<Forsa> all) {
    final store = Store.instance;
    void next() => setState(() {});
    if (!store.onboarded) {
      return TrackScreen(
        'onboarding',
        child: OnboardingScreen(all: all, onDone: next),
      );
    }
    if (store.intro < introVersion) {
      return TrackScreen('onboarding', child: OnboardingScreen(onDone: next));
    }
    final account = Account.instance;
    if (account.ready && !account.signedIn && !store.signInAsked) {
      return TrackScreen('signin', child: SignInScreen(onDone: next));
    }
    return HomeScreen(all: all);
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return ValueListenableBuilder(
      valueListenable: Store.revision,
      builder: (context, _, _) => MaterialApp(
        title: 'مِثقال',
        navigatorKey: _navigator,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: switch (Store.instance.theme) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: Theme.of(context).appBarTheme.systemOverlayStyle!,
          child: RepaintBoundary(key: screenKey, child: child),
        ),
        home: all == null ? const Scaffold() : _first(all),
      ),
    );
  }
}
