import 'package:mithqal/theme/app_theme.dart';
import 'package:mithqal/services/platform.dart';
import 'package:mithqal/services/digits.dart';
import 'package:mithqal/screens/feedback_screen.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mithqal/main.dart';
import 'package:mithqal/screens/home_screen.dart';
import 'package:mithqal/screens/prayer_screen.dart';
import 'package:mithqal/services/content.dart';
import 'package:mithqal/widgets/home_footer.dart';
import 'package:mithqal/services/share_image.dart';
import 'package:mithqal/services/occasions.dart';
import 'package:mithqal/services/forsa.dart';
import 'package:mithqal/services/moment.dart';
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
    Content.current = Content.parse(
      File('assets/data/content.json').readAsStringSync(),
    );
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

  test('only the intentions the person picked are shown', () {
    expect(todayNiyya(const [], const []), isNull);
    final mine = [generalNiyyat.first.text, niyyaOfJob('teacher')!.text];
    final seen = <String>{};
    for (var d = 1; d <= 4; d++) {
      clock = () => DateTime(2027, 1, d, 12);
      seen.add(todayNiyya(mine, const [])!.text);
    }
    expect(seen, mine.toSet());

    final own = [const OwnNiyya('أصلح بين اتنين', 'out').encode()];
    expect(todayNiyya(mine, own, occasion: 'out')!.text, 'أصلح بين اتنين');
    expect(mine, contains(todayNiyya(mine, own)!.text));
  });

  test('what the person said about themselves shapes the intentions', () {
    List<String> texts(List<Niyya> l) => [for (final n in l) n.text];
    expect(texts(workNiyyat()), texts(generalNiyyat));
    final orphan = texts(workNiyyat(father: false, mother: true, minor: true));
    expect(orphan, containsAll(['أبرّ أمي', 'أدعي لأبويا وأتصدق عنه']));
    expect(orphan, isNot(contains('أكفي ولادي')));
    expect(
      texts(workNiyyat(father: false, mother: false)),
      contains('أدعي لأبويا وأمي وأتصدق عنهم'),
    );
  });

  test('the moment follows the adhan and the place', () {
    final day = DateTime(2026, 12, 29);
    DateTime t(int h, int m) => DateTime(2026, 12, 29, h, m);
    final adhans = [t(5, 16), t(11, 57), t(14, 45), t(17, 5), t(18, 28)];
    Moment at(int h, int m, {bool mosque = false}) =>
        momentAt(t(h, m), adhans, iqamaAfter, inMosque: mosque);
    expect(day.day, 29);
    expect(at(14, 46, mosque: true).titles.first, 'أربع قبل العصر');
    expect(at(17, 6, mosque: true).titles, isNot(contains('أربع قبل العصر')));
    expect(at(15, 10).prayed, 'العصر');
    expect(at(16, 0).adhkar, 'evening');
    expect(at(13, 0).titles, isEmpty);
    final titles = {for (final f in all) f.title};
    for (var h = 0; h < 24; h++) {
      expect(titles, containsAll(at(h, 1).titles));
      expect(titles, containsAll(at(h, 1, mosque: true).titles));
    }
  });

  test('the last third, and the working hours', () {
    final day = DateTime(2027, 1, 4);
    final adhans = adhansOn(day, (30.04, 31.23));
    final m = momentAt(
      adhans[0].subtract(const Duration(hours: 1)),
      adhans,
      iqamaAfter,
    );
    expect(m.titles.first, 'التلت الأخير من الليل');
    final store = Store.instance
      ..workAt = 9 * 60
      ..workEnd = 21 * 60;
    expect(atWork(store, DateTime(2027, 1, 4, 12)), isTrue);
    expect(atWork(store, DateTime(2027, 1, 5, 0, 19)), isFalse);
    store
      ..workAt = null
      ..workEnd = null;
  });

  test('places are followed around the prayers, not all day', () {
    final now = DateTime(2027, 1, 4);
    final spans = watchWindows(Store.instance, now, days: 2);
    bool on(DateTime t) => spans.any(
      (s) =>
          t.millisecondsSinceEpoch >= s[0] && t.millisecondsSinceEpoch < s[1],
    );
    final adhans = adhansOn(now, Store.instance.prayerAt);
    expect(on(adhans[2].subtract(const Duration(minutes: 10))), isTrue);
    expect(on(DateTime(2027, 1, 4, 9)), isFalse);
    var total = 0;
    for (final s in spans) {
      total += s[1] - s[0];
    }
    expect(total, lessThan(const Duration(hours: 24).inMilliseconds));
  });

  test('fasts, the week\'s relative, Friday and the widget', () {
    final store = Store.instance;
    // Every day of a year: nothing on a feast or in Ramadan.
    var white = 0, arafa = 0;
    for (var i = 0; i < 354; i++) {
      final day = DateTime(2027, 3, 12 + i);
      final fast = fastOn(day, weekly: false, monthly: true);
      if (fast?.$1 == 'الأيام البيض') white++;
      if (fast?.$1 == 'يوم عرفة') arafa++;
    }
    expect(arafa, 1);
    expect(white, inInclusiveRange(30, 33));
    final kin = [const Kin('أ').encode(), const Kin('ب').encode()];
    // 2027-01-01 is a Friday: a new week, so the other one.
    final thu = kinOfWeek(kin, DateTime(2026, 12, 31))!.name;
    final fri = kinOfWeek(kin, DateTime(2027, 1, 1))!.name;
    expect(fri, isNot(thu));
    expect(kinOfWeek(kin, DateTime(2027, 1, 7))!.name, fri);
    final now = DateTime(2027, 1, 1, 6);
    expect(Nudges.enabled(store, const []), isTrue);
    store.setReminds('friday', true);
    final events = buildEvents(store, null, now: now, days: 1);
    int friday(List<Map<String, Object>> list) => list
        .where((e) => e['kind'] == 'tip' && e['title'] != 'وقت الاستغفار')
        .length;
    expect(friday(events), greaterThan(3));
    store.setReminds('friday', false);
    final widget = widgetTimeline(all, store, now, days: 2);
    expect(widget.first['t'], now.millisecondsSinceEpoch);
    expect(widget.length, greaterThan(20));
    expect(widget.map((e) => e['title']), contains('ساعة الإجابة يوم الجمعة'));
  });

  testWidgets('the picture to send', (tester) async {
    await tester.runAsync(fonts);
    await tester.runAsync(() async {
      final png = await forsaPicture(all.first);
      expect(png.length, greaterThan(1000));
      if (Platform.environment.containsKey('SHOTS')) {
        File('/tmp/sh/picture.png').writeAsBytesSync(png);
      }
      final card = await passagePicture(
        const Passage(
          'يوم الجمعة',
          'قال رسول الله ﷺ',
          'إِنَّ مِنْ أَفْضَلِ أَيَّامِكُمْ يَوْمَ الْجُمُعَةِ',
          'أبو داود 1047 · صحيح',
          [],
        ),
      );
      if (Platform.environment.containsKey('SHOTS')) {
        File('/tmp/sh/card.png').writeAsBytesSync(card);
      }
    });
  });

  test('adhkar reminders follow the chosen time', () {
    final store = Store.instance;
    final day = DateTime(2027, 1, 4);
    final adhans = adhansOn(day, store.prayerAt);
    expect(azkarMoment(store, day, 'fajr').isAfter(adhans[0]), isTrue);
    // Cairo's sunrise, whatever zone the test runs in.
    expect(azkarMoment(store, day, 'sunrise').toUtc().hour, 5);
    store.setAzkarAt('morning', '${7 * 60}');
    store.setAzkarAt('evening', 'off');
    final events = buildEvents(store, null, now: day, days: 1);
    final morning = events.singleWhere((e) => e['kind'] == 'morningAzkar');
    expect(morning['t'], DateTime(2027, 1, 4, 7).millisecondsSinceEpoch);
    expect(events.where((e) => e['kind'] == 'eveningAzkar'), isEmpty);
    store.setAzkarAt('morning', 'fajr');
    store.setAzkarAt('evening', 'asr');
  });

  test('the Asr sunnah waits for the adhan', () {
    final asr = DateTime(2026, 12, 29, 14, 45);
    List<String> at(int h, int m) =>
        titlesFor(DateTime(2026, 12, 29, h, m), asr: asr);
    expect(at(13, 54), isNot(contains('أربع قبل العصر')));
    expect(at(14, 46).first, 'أربع قبل العصر');
    expect(at(15, 20), isNot(contains('أربع قبل العصر')));
  });

  test('the plan follows what was chosen', () {
    final store = Store.instance;
    final now = DateTime(2027, 1, 1, 0, 30); // A Friday.
    expect(Nudges.enabled(store, const []), isTrue);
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
    store.prayerAt = (30.04, 31.23);
    store.lessons = [const Lesson('تفسير', 6, 0, null, 'maghrib').encode()];
    final after = buildEvents(
      store,
      home,
      now: now,
      days: 7,
    ).singleWhere((e) => e['kind'] == 'lesson');
    final sat = DateTime(2027, 1, 2);
    expect(after['t'], adhansOn(sat, (30.04, 31.23))[3].millisecondsSinceEpoch);
    expect(after['title'], 'درسك بين المغرب والعشا: تفسير');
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

  test('the introduction words can come from the content file', () {
    final raw = File('assets/data/content.json').readAsStringSync();
    expect(Content.parse(raw)!.intro, hasLength(5));
    expect(Content.parse(raw)!.footer, isNotEmpty);
    final broken = raw.replaceFirst('"intro": [', '"intro": [1,');
    expect(Content.parse(broken)!.intro, isEmpty);
  });

  test('whoever goes out to work is met on the way', () {
    final store = Store.instance
      ..workAt = 9 * 60
      ..workEnd = 17 * 60
      ..workPlace = 'onsite';
    final on = buildEvents(store, null, now: DateTime(2027, 1, 2, 5));
    expect(on.where((e) => e['title'] == 'وانت في الطريق'), isNotEmpty);
    store
      ..workAt = null
      ..workEnd = null
      ..workPlace = null;
  });

  test('a student gets study intentions; a sister no wife-seeking one', () {
    expect(workNiyyat(student: true), studyNiyyat);
    expect(
      workNiyyat(female: true).any((n) => n.text.startsWith('أجهّز')),
      isFalse,
    );
  });

  test('a bad content file changes nothing', () {
    expect(Content.parse('{}'), isNull);
    final raw = File('assets/data/content.json').readAsStringSync();
    expect(Content.parse(raw.replaceFirst('"bashir",', '"gone",')), isNull);
  });

  test('a prayer marked as prayed is not asked about', () async {
    final store = Store.instance;
    final now = DateTime(2027, 1, 5, 1);
    expect(store.nudge('salat'), isFalse);
    store.setNudge('salat', true);
    int asks() => buildEvents(
      store,
      null,
      now: now,
      days: 1,
    ).where((e) => e['kind'] == 'salat').length;
    final before = asks();
    await store.togglePrayed(DateTime(2027, 1, 5), 2);
    expect(asks(), before - 1);
  });

  test('the home card keeps to the time of day', () {
    final day = DateTime(2027, 1, 5);
    final adhans = adhansOn(day, Store.instance.prayerAt);
    final sunrise = anchorOn(day, Store.instance.prayerAt, 'sunrise');
    final night = slotsAt(DateTime(2027, 1, 5, 1), adhans, sunrise, iqamaAfter);
    expect(night.contains('D'), isFalse);
    expect(
      slotsAt(DateTime(2027, 1, 5, 10), adhans, sunrise, iqamaAfter),
      contains('D'),
    );
    final times = Content.current!.times;
    expect(times['صلاة الضحى'], 'D');
    final titles = {for (final f in all) f.title};
    expect(titles.containsAll(times.keys), isTrue);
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
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      if (i == 0) await shot(tester, 'intro');
    }
    await tester.tap(find.text('الوتر'));
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pumpAndSettle();
    expect(find.text('فرصتك دلوقتي'), findsOneWidget);
    await shot(tester, 'now');
    await tester.scrollUntilVisible(
      find.text('يلا'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('يلا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('يلا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أخ'));
    await shot(tester, 'about');
    await tester.pumpAndSettle();
    expect(Store.instance.aboutDone, isTrue);
    expect(Store.instance.gender, 'm');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عملتها').first);
    await tester.pumpAndSettle();
    expect(Store.instance.doneToday, isNotEmpty);
    await tester.scrollUntilVisible(
      find.text('فلا تحقرنّ عملًا صغيرًا'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await shot(tester, 'footer');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('نيتك في الشغل إيه؟'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('نيتك في الشغل إيه؟'));
    await tester.tap(find.text('نيتك في الشغل إيه؟'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(generalNiyyat.first.text));
    await tester.pumpAndSettle();
    expect(Store.instance.myNiyyat, [generalNiyyat.first.text]);
    await shot(tester, 'pick');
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
      find.byTooltip('الإعدادات'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('أماكني'), findsOneWidget);
    await shot(tester, 'habits');
    final list = find.byType(Scrollable).first;
    Future<void> open(Finder f) async {
      await tester.scrollUntilVisible(f, 200, scrollable: list);
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await open(find.text('شغلي'));
    await open(find.text('تدريس'));
    expect(Store.instance.job, 'teacher');
    await open(find.text('دروسي'));
    await open(find.text('ضيف درس'));
    await tester.enterText(find.byType(TextField), 'تفسير');
    await shot(tester, 'lesson');
    await tester.tap(find.text('ضيفه'));
    await tester.pumpAndSettle();
    expect(Lesson.parse(Store.instance.lessons.single).after, 'asr');
    // Edited in place, not added again.
    await open(find.text('تفسير'));
    await tester.enterText(find.byType(TextField), 'فقه');
    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();
    expect(Lesson.parse(Store.instance.lessons.single).name, 'فقه');
    await open(find.text('أذكار الصباح والمساء'));
    expect(find.text('أذكار المساء'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    for (final (tab, name) in const [
      ('المواقف', 'situations'),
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

  testWidgets('the footer shows our other apps', (tester) async {
    await tester.runAsync(fonts);
    tester.view.physicalSize = const Size(360, 520);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = MethodChannel('mithqal/native');
    final messenger = tester.binding.defaultBinaryMessenger;
    // One of them installed, the rest not.
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.arguments == 'com.salahpath.app.azkar' ? 1 : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    // Read here: the asset cache may hold a load another test never finished.
    Store.instance.catalog = File(
      'assets/catalog/apps.json',
    ).readAsStringSync();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: SingleChildScrollView(child: HomeFooter())),
        ),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      await tester.pumpAndSettle();
    }
    expect(find.text('طمأنينة'), findsOneWidget);
    expect(find.byIcon(Icons.download_rounded), findsNWidgets(3));
    await shot(tester, 'footer_apps');
  });

  testWidgets('the screen is attached to feedback only when asked', (
    tester,
  ) async {
    var shrunk = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Native.channel,
      (call) async {
        if (call.method != 'shrinkImage') return null;
        shrunk++;
        return base64Encode(call.arguments as Uint8List);
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Native.channel,
        null,
      ),
    );
    final png = File('assets/brand/word.png').readAsBytesSync();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: FeedbackScreen(screen: png),
      ),
    );
    expect(shrunk, 0);
    await tester.tap(find.text('ضيف صورة الشاشة اللي كنت فيها'));
    await tester.pumpAndSettle();
    expect(shrunk, 1);
    await tester.tap(find.byTooltip('شيل الصورة'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
  });

  test('numbers in the interface are Arabic', () {
    expect(ar(2030), '٢٠٣٠');
    expect(ar('9:05 ص'), '٩:٠٥ ص');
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
