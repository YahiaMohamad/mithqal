import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/signin_screen.dart';
import 'services/account.dart';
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

  @override
  void initState() {
    super.initState();
    Updater.instance.listen();
    WidgetsBinding.instance.addObserver(this);
    _load();
    Insider.instance.start();
    Store.revision.addListener(_plan);
    _plan();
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
    }
    if (state == AppLifecycleState.paused) Insider.instance.stop();
  }

  Future<void> _load() async {
    await Account.instance.load();
    final all = await Forsa.load();
    setState(() => _all = all);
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
