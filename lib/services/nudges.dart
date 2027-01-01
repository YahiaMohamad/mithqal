import 'dart:convert';

import 'package:adhan/adhan.dart';

import 'content.dart';
import 'forsa.dart';
import 'occasions.dart';
import 'moment.dart';
import 'niyyat.dart';
import 'platform.dart';
import 'store.dart';
import 'khushu.dart';

/// A saved home or mosque. Kept on the phone only.
class Place {
  const Place(this.id, this.type, this.name, this.lat, this.lng);

  factory Place.fromJson(Map<String, dynamic> j) => Place(
    j['id'] as String,
    j['type'] as String,
    j['name'] as String,
    (j['lat'] as num).toDouble(),
    (j['lng'] as num).toDouble(),
  );

  final String id, type, name;
  final double lat, lng;

  Map<String, Object> toJson() => {
    'id': id,
    'type': type,
    'name': name,
    'lat': lat,
    'lng': lng,
  };
}

/// Something to say, with its source inside the words.
typedef Say = (String, String);

const placeMessages = <String, Say>{
  'leaveHome': (
    'وانت خارج',
    '«بسم الله، توكلت على الله، لا حول ولا قوة إلا بالله». يقال لك: هُديت وكُفيت ووُقيت. (أبو داود 5095)',
  ),
  'leaveToPray': (
    'رايح تصلي؟',
    '«من تطهر في بيته ثم مشى إلى بيت من بيوت الله… كانت خطوتاه إحداهما تحط خطيئة، والأخرى ترفع درجة». (مسلم 666)',
  ),
  'enterHome': (
    'حمد الله على السلامة',
    'اذكر الله وانت داخل، فالشيطان يقول: «لا مبيت لكم». (مسلم 2018)',
  ),
  'enterMosque': ('دخلت المسجد', '«اللهم افتح لي أبواب رحمتك». (مسلم 713)'),
  'enterMosqueBetween': (
    'دخلت المسجد',
    '«اللهم افتح لي أبواب رحمتك». وادعي لحد الإقامة: «لا يُرد الدعاء بين الأذان والإقامة». (أبو داود 521)',
  ),
  'leaveMosque': (
    'وانت خارج من المسجد',
    '«اللهم إني أسألك من فضلك». (مسلم 713)',
  ),
};

const sleepSays = <Say>[
  ('قبل ما تنام', 'اتوضى ونام على جنبك اليمين. (البخاري 6311)'),
  (
    'قبل ما تنام',
    'اقرا آية الكرسي: لا يزال عليك من الله حافظ لحد الصبح. (البخاري 3275)',
  ),
  (
    'قبل ما تنام',
    'آخر آيتين من البقرة: من قرأهما في ليلة كفتاه. (البخاري 5009)',
  ),
  ('قبل ما تنام', 'المعوذات: انفث في كفيك وامسح بيهم جسمك. (البخاري 5017)'),
  (
    'انوي قبل ما تنام',
    'انوي تقوم تصلي، ولو النوم غلبك يتكتب لك ما نويت ونومك صدقة. (النسائي 1787)',
  ),
  (
    'نام على ذكر وطهارة',
    'من بات طاهرًا على ذكر، فاستيقظ بالليل وسأل الله خيرًا أعطاه إياه. (أبو داود 5042)',
  ),
  (
    'اتوضى قبل ما تنام',
    '«من بات طاهرًا بات في شعاره ملك، فلا يستيقظ إلا قال الملك: اللهم اغفر لعبدك فلان، فإنه بات طاهرًا». (ابن حبان 1051)',
  ),
];

const dailySays = <Say>[
  ('صدقة خفيفة', '«اتقوا النار ولو بشق تمرة». (البخاري 1417)'),
  ('كلمة لقريبك', 'من أحب أن يُبسط له في رزقه، فليصل رحمه. (البخاري 5985)'),
  (
    'صفحة قرآن',
    '«اقرؤوا القرآن، فإنه يأتي يوم القيامة شفيعًا لأصحابه». (مسلم 804)',
  ),
  (
    'دقيقتين تسبيح',
    '«سبحان الله وبحمده» مائة مرة تحط الخطايا ولو كانت مثل زبد البحر. (البخاري 6405)',
  ),
];

const _ramadanSay = (
  'فطّر صائم',
  '«من فطر صائمًا كان له مثل أجره». (الترمذي 807)',
);

/// Ramadan 1448 and 1449, from the astronomical calendar.
bool isRamadan(DateTime d) =>
    _within(d, DateTime(2027, 2, 8), DateTime(2027, 3, 9)) ||
    _within(d, DateTime(2028, 1, 28), DateTime(2028, 2, 26));
bool _within(DateTime d, DateTime a, DateTime b) =>
    !d.isBefore(a) && d.isBefore(b.add(const Duration(days: 1)));

/// Minutes from the adhan to the iqama, roughly as in Egypt.
const iqamaAfter = [20, 15, 15, 8, 15];

/// Today's five adhans at [at].
List<DateTime> adhansOn(DateTime day, (double, double) at) {
  final times = PrayerTimes(
    Coordinates(at.$1, at.$2),
    DateComponents.from(day),
    CalculationMethod.egyptian.getParameters()..madhab = Madhab.shafi,
  );
  return [
    for (final t in [
      times.fajr,
      times.dhuhr,
      times.asr,
      times.maghrib,
      times.isha,
    ])
      t.toLocal(),
  ];
}

/// When each of the day's five stops being on time. Isha is given two hours.
List<DateTime> prayerEnds(DateTime day, (double, double) at) {
  final five = adhansOn(day, at);
  return [
    anchorOn(day, at, 'sunrise'),
    five[2],
    five[3],
    five[4],
    five[4].add(const Duration(hours: 2, minutes: 30)),
  ];
}

/// The moment one of [anchors] falls on [day].
DateTime anchorOn(DateTime day, (double, double) at, String anchor) {
  if (anchor == 'sunrise') {
    return PrayerTimes(
      Coordinates(at.$1, at.$2),
      DateComponents.from(day),
      CalculationMethod.egyptian.getParameters(),
    ).sunrise.toLocal();
  }
  return adhansOn(day, at)[const {
    'fajr': 0,
    'dhuhr': 1,
    'asr': 2,
    'maghrib': 3,
    'isha': 4,
  }[anchor]!];
}

/// A lesson the person added: weekly, reminded an hour before.
/// Lessons are often set by a prayer, not a clock. In the order of the day.
const lessonAfter = {
  'fajr': 'بعد الفجر',
  'dhuhr': 'بعد الضهر',
  'asr': 'بعد العصر',
  'maghrib': 'بين المغرب والعشا',
  'isha': 'بعد العشا',
};

class Lesson {
  const Lesson(this.name, this.weekday, this.minute, [this.place, this.after]);

  factory Lesson.parse(String raw) {
    final j = json.decode(raw) as Map<String, dynamic>;
    return Lesson(
      j['name'] as String,
      j['day'] as int,
      j['minute'] as int,
      j['place'] as String?,
      j['after'] as String?,
    );
  }

  final String name;
  final int weekday, minute;

  /// The name of a saved mosque, if the person tied the lesson to one.
  final String? place;

  /// A key of [lessonAfter] when the lesson follows a prayer; then [minute]
  /// is not used.
  final String? after;

  String encode() => json.encode({
    'name': name,
    'day': weekday,
    'minute': minute,
    if (place != null) 'place': place,
    if (after != null) 'after': after,
  });
}

/// Everything to be said over the coming weeks, oldest first. Pure, so it can
/// be tested; [at] is where prayer times are worked out for.
List<Map<String, Object>> buildEvents(
  Store store,
  Place? at, {
  required DateTime now,
  int days = 45,
  bool noMosque = true,
}) {
  final out = <Map<String, Object>>[];
  void add(DateTime t, Map<String, Object> event) {
    // The last hour stays: a late alarm, and "is it prayer time?", need it.
    if (t.isAfter(now.subtract(const Duration(hours: 1)))) {
      out.add({'t': t.millisecondsSinceEpoch, ...event});
    }
  }

  // The mosque is said only to someone who told us he is a man.
  final man = store.gender == 'm';
  for (var i = -1; i < days; i++) {
    final day = DateTime(now.year, now.month, now.day + i);
    final n =
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    DateTime clockAt(int minute) =>
        DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);

    final said = <String>{};
    if (at != null && store.nudge('adhan')) {
      final times = PrayerTimes(
        Coordinates(at.lat, at.lng),
        DateComponents.from(day),
        CalculationMethod.egyptian.getParameters()..madhab = Madhab.shafi,
      );
      final five = [
        times.fajr,
        times.dhuhr,
        times.asr,
        times.maghrib,
        times.isha,
      ];
      final content = Content.current;
      for (var p = 0; p < 5 && content != null; p++) {
        final adhan = five[p].toLocal();
        // Fridays have their own advice at noon; the turns move by day, so
        // two prayers of one day do not say the same.
        final keys = man ? content.prayers[p] : content.women;
        var pick = keys[(n + p) % keys.length];
        for (var k = 1; k < keys.length && said.contains(pick); k++) {
          pick = keys[(n + p + k) % keys.length];
        }
        said.add(pick);
        final steps = khushuNow(store);
        final step = steps.isEmpty
            ? ''
            : '\nخطوتك للخشوع: ${steps[(n + p) % steps.length]}';
        final passage = content.messages[pick]!;
        final inside =
            content.messages[content.mosque[(n + p) % content.mosque.length]]!;
        add(adhan.add(const Duration(minutes: 5)), {
          'kind': 'adhan',
          'until': adhan
              .add(Duration(minutes: iqamaAfter[p]))
              .millisecondsSinceEpoch,
          'title': 'أذّن ${prayerNames[p]}: ${passage.title}',
          // Where no mosque is saved, we cannot know: say it either way.
          'body':
              '${passage.text}\n${passage.ref}$step${man && noMosque ? '\nإن كنت في المسجد فادعُ قبل الإقامة.' : ''}',
          'card': json.encode(
            Passage(passage.title, passage.who, passage.text, passage.ref, [
              ...passage.more,
              ('${content.dua.title}: بين الأذان والإقامة', content.dua.text),
            ]),
          ),
          // Already at the mosque: only the time of the prayer being answered.
          'mosqueTitle': inside.title,
          'mosque': '${inside.text}\n${inside.ref}',
          'mosqueCard': json.encode(inside),
        });
      }
    }
    // Before a prayer's time runs out, for whoever has not marked it.
    final content = Content.current;
    if (content != null && store.nudge('salat')) {
      final prayed = store.prayed(day);
      for (final (p, end) in prayerEnds(
        day,
        at == null ? store.prayerAt : (at.lat, at.lng),
      ).indexed) {
        if (prayed.contains(p)) continue;
        add(end.subtract(Duration(minutes: p == 0 ? 20 : 30)), {
          'kind': 'salat',
          'title': p == 4
              ? 'صلّيت العشاء؟'
              : 'وقت ${prayerNames[p]} على وشك الخروج',
          'body': '${content.salat.text}\n${content.salat.ref}',
          'card': json.encode(content.salat),
        });
      }
    }
    if (content != null && store.nudge('tips')) {
      for (final tip in content.tips) {
        if (tip.days.isNotEmpty && !tip.days.contains(day.weekday)) continue;
        // Friday's switch covers its advice.
        if (tip.days.isNotEmpty && !store.reminds('friday')) continue;
        final say = tip.sayTo(store.gender);
        if (say.isEmpty) continue;
        add(
          anchorOn(
            day,
            store.prayerAt,
            tip.anchor,
          ).add(Duration(minutes: tip.offset)),
          {
            'kind': 'tip',
            'title': say,
            'body': tip.body.text,
            'card': json.encode(tip.body.titled(say)),
          },
        );
      }
    }
    final sleep = store.sleepAt;
    if (sleep != null) {
      final (title, body) = sleepSays[n % sleepSays.length];
      // Twenty minutes before; an hour after midnight belongs to this night.
      final t = clockAt(sleep).add(Duration(days: sleep < 12 * 60 ? 1 : 0));
      add(t.subtract(const Duration(minutes: 20)), {
        'kind': 'sleep',
        'title': title,
        'body': body,
      });
    }
    final work = store.workAt;
    if (work != null && store.workDays.contains(day.weekday)) {
      // At the start, then every two and a half hours until work ends; a
      // night shift ends on the next day.
      var end = store.workEnd ?? work;
      if (end < work) end += 24 * 60;
      // Whoever goes out to work is also met on the way there.
      if (store.workPlace == 'onsite' || store.workPlace == 'both') {
        final niyya = todayNiyya(
          store.myNiyyat,
          store.ownNiyyat,
          day: n,
          work: store.readyWorkNiyyat,
        );
        add(clockAt(work).subtract(const Duration(minutes: 20)), {
          'kind': 'work',
          'title': 'وانت في الطريق',
          'body': niyya == null
              ? 'جهّز نيتك قبل ما توصل.'
              : 'نيتك: ${niyya.text}',
        });
      }
      for (var m = work, k = 0; m <= end; m += 150, k++) {
        final niyya = todayNiyya(
          store.myNiyyat,
          store.ownNiyyat,
          day: n + k,
          work: store.readyWorkNiyyat,
        );
        add(clockAt(work).add(Duration(minutes: m - work)), {
          'kind': 'work',
          'title': niyya == null ? 'نيتك إيه النهارده؟' : 'جدد نيتك',
          'body': niyya == null
              ? 'افتح مِثقال واختار نيتك في ${store.student ? 'الدراسة' : 'الشغل'}.'
              : niyya.hadith.isEmpty
              ? niyya.text
              : '${niyya.text}. «${niyya.hadith}» (${niyya.reference})',
        });
      }
    }
    if (store.nudge('daily')) {
      final (title, body) = isRamadan(day) && n.isEven
          ? _ramadanSay
          : dailySays[n % dailySays.length];
      add(clockAt(17 * 60 + 10), {
        'kind': 'daily',
        'title': title,
        'body': body,
      });
    }
    for (final (slot, title, body) in const [
      (
        'morning',
        'أذكار الصباح',
        '﴿وَسَبِّحْ بِحَمْدِ رَبِّكَ قَبْلَ طُلُوعِ الشَّمْسِ﴾ (طه 130)',
      ),
      (
        'evening',
        'أذكار المساء',
        '﴿وَسَبِّحْ بِحَمْدِ رَبِّكَ بِالْعَشِيِّ وَالْإِبْكَارِ﴾ (غافر 55)',
      ),
    ]) {
      final at = store.azkarAt(slot);
      // Nothing for what is already marked as done today.
      if (at == 'off' ||
          (i == 0 && store.doneToday.contains('اليوم والليلة|$title'))) {
        continue;
      }
      add(azkarMoment(store, day, at), {
        'kind': '${slot}Azkar',
        'title': title,
        'body': body,
      });
    }
    if (store.lastThirdNotice) {
      final fajr = adhansOn(day, store.prayerAt)[0];
      final before = adhansOn(
        DateTime(day.year, day.month, day.day - 1),
        store.prayerAt,
      )[3];
      add(lastThird(before, fajr), {
        'kind': 'third',
        'title': 'بدأ التلت الأخير من الليل',
        'body':
            '«من يدعوني فأستجيب له، من يسألني فأعطيه، من يستغفرني فأغفر له». (البخاري 1145)',
      });
    }
    // The evening before, in time to mean it and to wake for suhur.
    final fast = fastOn(
      DateTime(day.year, day.month, day.day + 1),
      weekly: store.reminds('fastWeekly'),
      monthly: store.reminds('fastMonthly'),
    );
    if (fast != null) {
      add(clockAt(21 * 60), {
        'kind': 'fast',
        'title': 'بكرة ${fast.$1}',
        'body': fast.$2,
      });
    }
    final kin = day.weekday == DateTime.friday && store.nudge('kin')
        ? kinOfWeek(store.kin, day)
        : null;
    if (kin != null) {
      add(clockAt(16 * 60), {
        'kind': 'kin',
        'title': 'اسأل على ${kin.name}',
        'body':
            '«من أحب أن يبسط له في رزقه وينسأ له في أثره فليصل رحمه». (البخاري 5986)',
      });
    }
    for (final raw in store.lessons) {
      final lesson = Lesson.parse(raw);
      if (lesson.weekday != day.weekday) continue;
      // A clock time is reminded an hour ahead; a lesson after a prayer, at
      // that prayer's adhan.
      final prayer = lessonAfter.keys.toList().indexOf(lesson.after ?? '');
      final where = lesson.place == null ? '' : ' (${lesson.place})';
      final at = prayer < 0
          ? clockAt(lesson.minute).subtract(const Duration(hours: 1))
          : adhansOn(day, store.prayerAt)[prayer];
      final title = prayer < 0
          ? 'درسك بعد ساعة: ${lesson.name}$where'
          : 'درسك ${lessonAfter[lesson.after]}: ${lesson.name}$where';
      add(at, {
        'kind': 'lesson',
        'title': title,
        'body':
            '«من سلك طريقًا يلتمس فيه علمًا سهّل الله له به طريقًا إلى الجنة». (مسلم 2699)',
      });
    }
  }
  out.sort((a, b) => (a['t'] as int).compareTo(b['t'] as int));
  return out;
}

/// Whether [now] is inside the working hours that were set. A shift that ends
/// past midnight still belongs to the day it started.
bool atWork(Store store, DateTime now) {
  final start = store.workAt;
  if (start == null) return false;
  var end = store.workEnd ?? start + 9 * 60;
  if (end <= start) end += 24 * 60;
  for (final back in [0, 1]) {
    final day = DateTime(now.year, now.month, now.day - back);
    final minute = now.hour * 60 + now.minute + back * 24 * 60;
    if (store.workDays.contains(day.weekday) &&
        minute >= start &&
        minute < end) {
      return true;
    }
  }
  return false;
}

/// When the places are worth following closely: around each prayer, and around
/// the start and the end of work. In milliseconds, overlaps joined.
List<List<int>> watchWindows(Store store, DateTime now, {int days = 45}) {
  final spans = <(DateTime, DateTime)>[];
  void add(DateTime at, int before, int after) => spans.add((
    at.subtract(Duration(minutes: before)),
    at.add(Duration(minutes: after)),
  ));
  for (var i = -1; i < days; i++) {
    final day = DateTime(now.year, now.month, now.day + i);
    final adhans = adhansOn(day, store.prayerAt);
    for (var p = 0; p < 5; p++) {
      add(adhans[p], 20, iqamaAfter[p] + 40);
    }
    final start = store.workAt;
    if (start != null && store.workDays.contains(day.weekday)) {
      DateTime at(int m) => DateTime(day.year, day.month, day.day, 0, m);
      add(at(start), 45, 15);
      var end = store.workEnd;
      if (end != null) {
        if (end <= start) end += 24 * 60;
        add(at(end), 10, 60);
      }
    }
  }
  spans.sort((a, b) => a.$1.compareTo(b.$1));
  final out = <List<int>>[];
  for (final (from, to) in spans) {
    if (to.isBefore(now)) continue;
    final a = from.millisecondsSinceEpoch, b = to.millisecondsSinceEpoch;
    if (out.isNotEmpty && a <= out.last[1]) {
      if (b > out.last[1]) out.last[1] = b;
    } else {
      out.add([a, b]);
    }
  }
  return out;
}

/// What the widget shows from each moment on, for a week ahead: the same
/// choice the home screen makes, taking turns.
List<Map<String, Object>> widgetTimeline(
  List<Forsa> all,
  Store store,
  DateTime now, {
  int days = 7,
}) {
  final marks = <DateTime>{now};
  for (var i = 0; i < days; i++) {
    final day = DateTime(now.year, now.month, now.day + i);
    final adhans = adhansOn(day, store.prayerAt);
    for (final h in const [0, 3, 7, 12, 17, 21]) {
      marks.add(DateTime(day.year, day.month, day.day, h));
    }
    for (var p = 0; p < 5; p++) {
      final iqama = adhans[p].add(Duration(minutes: iqamaAfter[p]));
      marks.addAll([adhans[p], iqama, iqama.add(const Duration(minutes: 40))]);
    }
    marks.add(
      lastThird(adhans[3].subtract(const Duration(days: 1)), adhans[0]),
    );
    marks.add(adhans[3].subtract(const Duration(hours: 1)));
  }
  final sorted = [
    for (final t in marks)
      if (!t.isBefore(now)) t,
  ]..sort();
  return [
    for (final (i, t) in sorted.indexed)
      () {
        final moment = momentAt(t, adhansOn(t, store.prayerAt), iqamaAfter);
        final picks = pickNow(all, t, const {});
        final top = moment.titles.isEmpty
            ? picks[(store.turn + i) % picks.length]
            : all.firstWhere((f) => f.title == moment.titles.first);
        return <String, Object>{
          't': t.millisecondsSinceEpoch,
          'title': top.title,
          'text': top.text,
          'ref': top.reference,
        };
      }(),
  ];
}

/// The times offered for each set of adhkar; a clock time can be picked too.
const azkarTimes = {
  'morning': {'fajr': 'بعد الفجر', 'sunrise': 'بعد الشروق (الضحى)'},
  'evening': {'asr': 'بعد العصر', 'maghrib': 'بعد المغرب'},
};

/// The moment of [day] that [at] stands for.
DateTime azkarMoment(Store store, DateTime day, String at) {
  final minute = int.tryParse(at);
  if (minute != null) {
    return DateTime(day.year, day.month, day.day, 0, minute);
  }
  if (at == 'sunrise') {
    return PrayerTimes(
      Coordinates(store.prayerAt.$1, store.prayerAt.$2),
      DateComponents.from(day),
      CalculationMethod.egyptian.getParameters(),
    ).sunrise.toLocal().add(const Duration(minutes: 20));
  }
  final p = const {'fajr': 0, 'asr': 2, 'maghrib': 3}[at]!;
  return adhansOn(
    day,
    store.prayerAt,
  )[p].add(Duration(minutes: iqamaAfter[p] + 15));
}

class Nudges {
  /// Whether anything that sends a notification has been turned on. Nothing is
  /// sent to someone who never asked.
  static bool enabled(Store store, List<Place> places) =>
      store.lastThirdNotice ||
      store.azkarAt('morning') != 'off' ||
      store.azkarAt('evening') != 'off' ||
      store.reminds('friday') ||
      store.reminds('fastWeekly') ||
      store.reminds('fastMonthly') ||
      (store.kin.isNotEmpty && store.nudge('kin')) ||
      places.isNotEmpty ||
      store.sleepAt != null ||
      store.workAt != null ||
      store.lessons.isNotEmpty;

  static Future<List<Place>> places() async => [
    for (final j in json.decode(await Native.places()) as List)
      Place.fromJson(j as Map<String, dynamic>),
  ];

  static Future<void> savePlaces(List<Place> list, {String? inside}) =>
      Native.setPlaces(
        json.encode([for (final p in list) p.toJson()]),
        inside: inside,
      );

  /// Rebuilds the plan and hands it to Android.
  static Future<void> sync() async {
    if (Content.current == null) await Content.load();
    final store = Store.instance;
    final all = await places();
    final at =
        all.where((p) => p.type == 'home').firstOrNull ?? all.firstOrNull;
    if (at != null) store.prayerAt = (at.lat, at.lng);
    final on = enabled(store, all);
    final out = todayNiyya(store.myNiyyat, store.ownNiyyat, occasion: 'out');
    await Native.setNudges(
      json.encode({
        'events': on
            ? buildEvents(
                store,
                at,
                now: clock(),
                noMosque: !all.any((p) => p.type == 'mosque'),
              )
            : const [],
        // The home screen widget needs no permission, so no `on` here.
        'widget': widgetTimeline(await Forsa.load(), store, clock()),
        'watch': on && store.nudge('places') && store.nudge('live')
            ? watchWindows(store, clock())
            : const [],
        'places': {
          if (on && store.nudge('places'))
            for (final e in placeMessages.entries)
              e.key: {
                'title': e.value.$1,
                'body': e.key == 'leaveHome' && out != null
                    ? 'نيتك: ${out.text}\n${e.value.$2}'
                    : e.value.$2,
              },
        },
      }),
    );
  }
}
