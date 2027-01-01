import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mithqal/screens/khushu_screen.dart';
import 'package:mithqal/services/khushu.dart';
import 'package:mithqal/theme/app_theme.dart';
import 'package:mithqal/main.dart';
import 'package:mithqal/services/nudges.dart';
import 'package:mithqal/services/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> fonts() async {
  for (final (family, files) in const [
    ('Plex', ['IBMPlexSansArabic-Regular', 'IBMPlexSansArabic-Bold']),
    ('Scheherazade', ['ScheherazadeNew-Regular']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(
          ByteData.view(File('assets/fonts/$f.ttf').readAsBytesSync().buffer),
        ),
      );
    }
    await loader.load();
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.load();
  });

  testWidgets('feedback and settings sit in the same place everywhere', (
    tester,
  ) async {
    await tester.runAsync(fonts);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // The largest font a phone offers, on a narrow screen.
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    Store.instance
      ..onboarded = true
      ..intro = 2
      ..signInAsked = true;
    await tester.pumpWidget(const MithqalApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();

    Finder feedback() => find.byTooltip('ابعت رأيك أو مشكلة');
    for (final tab in ['دلوقتي', 'المواقف', 'الفضائل']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(feedback(), findsOneWidget);
      expect(find.byTooltip('الإعدادات'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('ابعت رأيك'), findsOneWidget);
    expect(find.text('تطبيقاتنا'), findsOneWidget);
    expect(feedback(), findsOneWidget);
    expect(find.byTooltip('الإعدادات'), findsNothing);
    await shot(tester, 'large_settings');
    await tester.scrollUntilVisible(
      find.text('غامق'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('غامق'));
    await tester.tap(find.text('غامق'));
    await tester.pumpAndSettle();
    expect(Store.instance.theme, 'dark');
    await tester.scrollUntilVisible(
      find.text('عن الناشر'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    // Back goes one step: settings, then the first tab.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('فرصتك دلوقتي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pass over an offer, and tick the adhkar where they are', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Half an hour after the noon adhan, whatever zone the test runs in.
    final noon = adhansOn(DateTime(2027, 1, 4), Store.instance.prayerAt)[1];
    clock = () => noon.toLocal().add(const Duration(minutes: 30));
    addTearDown(() => clock = DateTime.now);
    Store.instance
      ..onboarded = true
      ..intro = 2
      ..signInAsked = true;
    rootBundle.clear();
    await tester.pumpWidget(const MithqalApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();

    String top() => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .skipWhile((t) => !t.startsWith('فرصتك دلوقتي'))
        .elementAt(1);
    final first = top();
    final hero = find.text('عملتها');
    await tester.fling(hero, const Offset(300, 0), 1000);
    await tester.pumpAndSettle();
    expect(top(), isNot(first));
    await tester.fling(hero, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(top(), first);

    final said = find.text('قلتها ✓');
    await tester.ensureVisible(said.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('أذكار بعد الصلاة'), findsOneWidget);
    await tester.tap(said.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('أذكار بعد الصلاة'), findsNothing);
    expect(Store.instance.doneToday.single, startsWith('after:'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('choose khushu steps and write one', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const KhushuScreen()),
    );
    await tester.tap(find.text('ردد ورا المؤذن'));
    await tester.scrollUntilVisible(
      find.byType(TextField),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField), 'أقفل الإشعارات');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(khushuNow(Store.instance), ['ردد ورا المؤذن', 'أقفل الإشعارات']);
    expect(tester.takeException(), isNull);
  });
}

/// Screenshots for review: `SHOTS=1 flutter test --update-goldens`.
Future<void> shot(WidgetTester tester, String name) async {
  if (!Platform.environment.containsKey('SHOTS')) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots/$name.png'),
  );
}
