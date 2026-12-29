import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mithqal/main.dart';
import 'package:mithqal/screens/home_screen.dart';
import 'package:mithqal/screens/prayer_screen.dart';
import 'package:mithqal/services/forsa.dart';
import 'package:mithqal/services/niyyat.dart';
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
  final all = Forsa.parse(File('assets/data/furas.json').readAsStringSync());

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.load();
    clock = DateTime.now;
  });

  test('every referenced title exists', () {
    final titles = {for (final f in all) f.title};
    for (var day = 0; day < 7; day++) {
      for (var h = 0; h < 24; h++) {
        final picks = titlesFor(DateTime(2027, 1, 1 + day, h));
        expect(picks, isNotEmpty);
        expect(titles.containsAll(picks), isTrue, reason: '$picks');
      }
    }
    for (final (_, _, list) in situations) {
      expect(titles.containsAll(list), isTrue, reason: '$list');
    }
    for (final (_, _, _, title) in afterPrayer) {
      expect(
        all.any((f) => f.section == 'بعد كل صلاة' && f.title == title),
        isTrue,
        reason: title,
      );
    }
    expect({for (final f in all) f.id}.length, all.length);
  });

  test('streak forgives one missed day', () async {
    Future<void> on(int day) async {
      clock = () => DateTime(2027, 1, day, 12);
      await Store.instance.toggle('x');
    }

    for (final d in [1, 2, 3, 5, 6]) {
      await on(d);
    }
    expect(Store.instance.streak, 5);
    clock = () => DateTime(2027, 1, 9, 12);
    expect(Store.instance.streak, 0);
    expect(Store.instance.monthAtoms, 5);
  });

  test('a picked job takes every other day', () {
    final seen = <String>{};
    for (var d = 1; d <= 10; d++) {
      clock = () => DateTime(2027, 1, d, 12);
      seen.add(todayNiyya('teacher').text);
      expect(generalNiyyat, contains(todayNiyya(null)));
    }
    expect(seen, contains(niyyaOfJob('teacher')!.text));
    expect(seen.length, greaterThan(3));
  });

  test('the plan follows what was chosen', () {
    final store = Store.instance;
    final now = DateTime(2027, 1, 1, 0, 30); // A Friday.
    expect(Nudges.enabled(store, const []), isFalse);
    const home = Place('1', 'home', 'البيت', 30.04, 31.23);
    store.sleepAt = 0; // Midnight belongs to the night before.
    store.workAt = 9 * 60;
    store.lessons = [const Lesson('فقه', 6, 18 * 60).encode()];
    final events = buildEvents(store, home, now: now, days: 7);
    final times = [for (final e in events) e['t'] as int];
    expect(times, [...times]..sort());
    expect(
      times.first,
      greaterThan(
        now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
      ),
    );
    int count(String k) => events.where((e) => e['kind'] == k).length;
    expect(count('adhan'), 35);
    expect(count('work'), 6, reason: 'not on Friday');
    expect(count('lesson'), 1);
    expect(count('sleep'), 8, reason: 'the one half an hour ago stays');
    store.gender = 'f';
    final hers = buildEvents(store, home, now: now, days: 1);
    expect(
      hers
          .where((e) => e['kind'] == 'adhan')
          .every((e) => !(e['body'] as String).contains('المسجد')),
      isTrue,
    );
    store.setNudge('adhan', false);
    expect(
      buildEvents(store, home, now: now).any((e) => e['kind'] == 'adhan'),
      isFalse,
    );
  });

  test('search ignores harakat', () {
    expect(plain('الأَعْمَالُ'), 'الاعمال');
  });

  testWidgets('onboarding, then every tab, without overflow', (tester) async {
    await tester.runAsync(fonts);
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    clock = () => DateTime(2027, 1, 4, 22);

    await tester.pumpWidget(const MithqalApp());
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الوتر'));
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pumpAndSettle();
    expect(find.text('فرصتك دلوقتي'), findsOneWidget);
    await shot(tester, 'now');
    await tester.tap(find.text('عملتها').first);
    await tester.pumpAndSettle();
    expect(Store.instance.doneToday, isNotEmpty);

    await tester.ensureVisible(find.text('جدد نيتك في الشغل'));
    await tester.tap(find.text('جدد نيتك في الشغل'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('تدريس'), 300);
    await tester.tap(find.text('تدريس'));
    await tester.pumpAndSettle();
    expect(Store.instance.job, 'teacher');
    await shot(tester, 'niyya');
    Store.instance
      ..married = true
      ..hasKids = true
      ..gender = 'f';
    await tester.pumpAndSettle();
    final ask = find.text('أيوه، وعلّمها لي');
    await tester.scrollUntilVisible(
      ask,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(ask);
    await tester.pumpAndSettle();
    await shot(tester, 'weak_ask');
    await tester.tap(ask);
    await tester.pumpAndSettle();
    expect(Store.instance.showWeak, isTrue);
    await tester.scrollUntilVisible(
      find.text('أحسن أدبهم'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('رُوي'), findsWidgets);
    await shot(tester, 'family');
    Store.instance.gender = null;
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byTooltip('تذكيراتي'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('تذكيراتي'));
    await tester.pumpAndSettle();
    expect(find.text('البيت والمساجد'), findsOneWidget);
    await shot(tester, 'habits');
    await tester.scrollUntilVisible(find.text('ضيف درس'), 300);
    await tester.ensureVisible(find.text('ضيف درس'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ضيف درس'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'تفسير');
    await tester.tap(find.text('ضيفه'));
    await tester.pumpAndSettle();
    expect(Store.instance.lessons, hasLength(1));
    await tester.scrollUntilVisible(find.text('بالليل'), 300);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    for (final (tab, name) in const [
      ('داخل على إيه؟', 'situations'),
      ('بعد الصلاة', 'prayer'),
      ('الفضائل', 'library'),
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      await shot(tester, name);
    }
    await tester.tap(find.text('أول ما تصحى'));
    await tester.pumpAndSettle();
    await shot(tester, 'forsa');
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
