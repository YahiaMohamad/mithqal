import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'niyyat.dart';

/// Overridable so tests can pin the time.
DateTime Function() clock = DateTime.now;

/// A day starts at 3am, so late-night deeds stay with their day.
DateTime dayOf([DateTime? at]) {
  final d = (at ?? clock()).subtract(const Duration(hours: 3));
  return DateTime.utc(d.year, d.month, d.day);
}

String dayKey([DateTime? at]) => dayOf(at).toIso8601String().substring(0, 10);

class Store {
  Store._(this._p);

  final SharedPreferences _p;

  static late Store instance;

  /// Bumped whenever something is marked done or the habits change.
  static final revision = ValueNotifier<int>(0);

  static Future<Store> load() async =>
      instance = Store._(await SharedPreferences.getInstance());

  Set<String> doneOn(DateTime day) =>
      (_p.getStringList('done_${dayKey(day.add(const Duration(hours: 12)))}') ??
              const [])
          .toSet();

  Set<String> get doneToday =>
      (_p.getStringList('done_${dayKey()}') ?? const []).toSet();

  /// Marks or unmarks a deed for today.
  Future<void> toggle(String id) async {
    final done = doneToday;
    if (!done.remove(id)) done.add(id);
    await _p.setStringList('done_${dayKey()}', done.toList());
    revision.value++;
  }

  /// Days in a row with at least one deed. One missed day in any seven is
  /// forgiven. A quiet today does not break the run yet.
  int get streak {
    var day = dayOf();
    if (doneOn(day).isEmpty) day = day.subtract(const Duration(days: 1));
    var run = 0, sinceMiss = 7;
    while (true) {
      if (doneOn(day).isNotEmpty) {
        run++;
        sinceMiss++;
      } else if (sinceMiss >= 6 &&
          doneOn(day.subtract(const Duration(days: 1))).isNotEmpty) {
        sinceMiss = 0;
      } else {
        return run;
      }
      day = day.subtract(const Duration(days: 1));
    }
  }

  /// Deeds marked since the first of this month.
  int get monthAtoms {
    // The calendar's month: on the first, before dawn, it starts empty.
    final today = clock();
    var n = 0;
    for (var d = 1; d <= today.day; d++) {
      n += doneOn(DateTime.utc(today.year, today.month, d)).length;
    }
    return n;
  }

  /// The last content file read from the network, and when.
  String? get content => _p.getString('content');
  set content(String? v) {
    v == null ? _p.remove('content') : _p.setString('content', v);
  }

  int get lastContentCheck => _p.getInt('contentCheck') ?? 0;
  set lastContentCheck(int v) => _p.setInt('contentCheck', v);

  /// The prayers (0 fajr … 4 isha) marked as prayed on a calendar day.
  Set<int> prayed(DateTime day) =>
      (_p.getStringList('prayed_${_calendar(day)}') ?? const [])
          .map(int.parse)
          .toSet();
  Future<void> togglePrayed(DateTime day, int prayer) async {
    final set = prayed(day);
    if (!set.remove(prayer)) set.add(prayer);
    await _p.setStringList('prayed_${_calendar(day)}', [
      for (final p in set) '$p',
    ]);
    revision.value++;
  }

  static String _calendar(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  List<String> get habits => _p.getStringList('habits') ?? const [];
  set habits(List<String> v) {
    _p.setStringList('habits', v);
    revision.value++;
  }

  /// Optional; null until picked.
  String? get job => _p.getString('job');
  set job(String? v) {
    v == null ? _p.remove('job') : _p.setString('job', v);
    revision.value++;
  }

  bool get married => _p.getBool('married') ?? false;
  set married(bool v) => _setBool('married', v);
  bool get hasKids => _p.getBool('hasKids') ?? false;
  set hasKids(bool v) => _setBool('hasKids', v);

  /// Null until asked: whether to show the lightly weak narrations.
  bool? get showWeak => _p.getBool('showWeak');
  set showWeak(bool? v) => v == null ? null : _setBool('showWeak', v);

  /// The work intentions the person picked, by their text.
  List<String> get myNiyyat => [
    for (final t in _p.getStringList('myNiyyat') ?? const <String>[])
      renamedNiyyat[t] ?? t,
  ];
  set myNiyyat(List<String> v) {
    _p.setStringList('myNiyyat', v);
    revision.value++;
  }

  /// «عرّفنا عليك»: all optional, null until answered, and never sent anywhere.
  /// [age] is `u18`, `18-30` or `30+`; a parent is true while alive.
  String? get age => _p.getString('age');
  set age(String? v) => _setString('age', v);
  bool? get marriedAnswer => _p.getBool('married');
  bool? get kidsAnswer => _p.getBool('hasKids');
  bool? get father => _p.getBool('father');
  bool? get mother => _p.getBool('mother');

  /// Sets or clears `married`, `hasKids`, `father` or `mother`.
  void answer(String key, bool? v) {
    v == null ? _p.remove(key) : _p.setBool(key, v);
    revision.value++;
  }

  /// `married`, `engaged`, `planning` or `single`; null until answered.
  String? get status =>
      _p.getString('status') ?? (marriedAnswer == true ? 'married' : null);
  set status(String? v) {
    answer('married', v == null ? null : v == 'married');
    _setString('status', v);
  }

  /// Counts openings, so the home screen offers something else each time.
  int get turn => _p.getInt('turn') ?? 0;
  void nextTurn() => _p.setInt('turn', turn + 1);

  bool get aboutDone => _p.getBool('aboutDone') ?? false;
  set aboutDone(bool v) => _setBool('aboutDone', v);

  List<Niyya> get readyWorkNiyyat => workNiyyat(
    married: marriedAnswer,
    hasKids: kidsAnswer,
    minor: age == 'u18',
    father: father,
    mother: mother,
    student: student,
    female: gender == 'f',
  );

  bool get student => job == 'student';

  /// `remote`, `onsite` or `both`; null until answered.
  String? get workPlace => _p.getString('workPlace');
  set workPlace(String? v) => _setString('workPlace', v);

  /// Intentions the person wrote, as JSON strings.
  List<String> get ownNiyyat => _p.getStringList('ownNiyyat') ?? const [];
  set ownNiyyat(List<String> v) {
    _p.setStringList('ownNiyyat', v);
    revision.value++;
  }

  /// Where prayer times are worked out for, as `lat,lng`; Cairo until a
  /// place is saved. No revision bump: it is only a copy for the screens.
  (double, double) get prayerAt {
    final p = (_p.getString('prayerAt') ?? '').split(',');
    final lat = double.tryParse(p.first), lng = double.tryParse(p.last);
    return lat == null || lng == null ? (30.0444, 31.2357) : (lat, lng);
  }

  set prayerAt((double, double) v) =>
      _p.setString('prayerAt', '${v.$1},${v.$2}');

  /// `m` or `f`; null until picked.
  String? get gender => _p.getString('gender');
  set gender(String? v) => _setString('gender', v);

  /// Minutes of the day; null means that reminder is off.
  int? get sleepAt => _p.getInt('sleepAt');
  set sleepAt(int? v) => _setInt('sleepAt', v);

  /// A notice when the last third of the night starts; on until switched off.
  bool get lastThirdNotice => _p.getBool('lastThird') ?? true;
  set lastThirdNotice(bool v) {
    _p.setBool('lastThird', v);
    revision.value++;
  }

  /// Friday and fasting reminders: on until switched off.
  bool reminds(String name) => _p.getBool('ask_$name') ?? true;
  void setReminds(String name, bool on) {
    _p.setBool('ask_$name', on);
    revision.value++;
  }

  /// The people the person wants to keep in touch with, as JSON strings.
  List<String> get kin => _p.getStringList('kin') ?? const [];
  set kin(List<String> v) {
    _p.setStringList('kin', v);
    revision.value++;
  }

  bool get askedNotifications => _p.getBool('askedNotifications') ?? false;
  set askedNotifications(bool v) => _p.setBool('askedNotifications', v);

  int? get workAt => _p.getInt('workAt');
  int? get workEnd => _p.getInt('workEnd');
  set workEnd(int? v) => _setInt('workEnd', v);
  set workAt(int? v) => _setInt('workAt', v);

  /// Weekdays worked, as in [DateTime.weekday]. Friday off by default.
  Set<int> get workDays =>
      (_p.getStringList('workDays') ?? const ['1', '2', '3', '4', '6', '7'])
          .map(int.parse)
          .toSet();
  set workDays(Set<int> v) {
    _p.setStringList('workDays', [for (final d in v) '$d']);
    revision.value++;
  }

  /// The person's own lessons, as JSON strings.
  List<String> get lessons => _p.getStringList('lessons') ?? const [];
  set lessons(List<String> v) {
    _p.setStringList('lessons', v);
    revision.value++;
  }

  /// `places`, `adhan` or `daily`; on until switched off.
  /// The end-of-time reminder is only for who asks for it.
  bool nudge(String name) => _p.getBool('nudge_$name') ?? name != 'salat';
  void setNudge(String name, bool on) {
    _p.setBool('nudge_$name', on);
    revision.value++;
  }

  /// The setup card stays away until this moment.
  int get setupHiddenUntil => _p.getInt('setupHidden') ?? 0;
  set setupHiddenUntil(int v) {
    _p.setInt('setupHidden', v);
    revision.value++;
  }

  void _setBool(String k, bool v) {
    _p.setBool(k, v);
    revision.value++;
  }

  void _setString(String k, String? v) {
    v == null ? _p.remove(k) : _p.setString(k, v);
    revision.value++;
  }

  void _setInt(String k, int? v) {
    v == null ? _p.remove(k) : _p.setInt(k, v);
    revision.value++;
  }

  /// Whether a home or mosque is saved; the places themselves stay native.
  bool get hasPlace => _p.getBool('hasPlace') ?? false;
  set hasPlace(bool v) {
    _p.setBool('hasPlace', v);
    revision.value++;
  }

  /// Chosen steps of the long goal, and the person's own.
  Set<String> get khushu => (_p.getStringList('khushu') ?? const []).toSet();
  set khushu(Set<String> v) {
    _p.setStringList('khushu', v.toList());
    revision.value++;
  }

  List<String> get khushuOwn => _p.getStringList('khushu_own') ?? const [];
  set khushuOwn(List<String> v) {
    _p.setStringList('khushu_own', v);
    revision.value++;
  }

  /// `system`, `light` or `dark`.
  String get theme => _p.getString('theme') ?? 'system';
  set theme(String v) {
    _p.setString('theme', v);
    revision.value++;
  }

  /// The last introduction seen.
  int get intro => _p.getInt('intro') ?? 0;
  set intro(int v) => _p.setInt('intro', v);

  bool get onboarded => _p.getBool('onboarded') ?? false;
  set onboarded(bool v) => _p.setBool('onboarded', v);

  bool get signInAsked => _p.getBool('signInAsked') ?? false;
  set signInAsked(bool v) => _p.setBool('signInAsked', v);

  String? get versions => _p.getString('versions');
  set versions(String? v) =>
      v == null ? _p.remove('versions') : _p.setString('versions', v);

  String? get catalog => _p.getString('catalog');
  set catalog(String? v) =>
      v == null ? _p.remove('catalog') : _p.setString('catalog', v);

  /// When to be reminded of the adhkar of [slot] (`morning`, `evening`): a
  /// key of `azkarTimes`, minutes of the day, or `off`.
  String azkarAt(String slot) {
    final chosen = _p.getString('azkar_$slot');
    if (chosen != null) return chosen;
    // Whoever switched off the old daily opener keeps it off.
    if (reminderChosen(slot) && !reminderOn(slot)) return 'off';
    return slot == 'morning' ? 'fajr' : 'asr';
  }

  void setAzkarAt(String slot, String at) {
    _p.setString('azkar_$slot', at);
    revision.value++;
  }

  bool reminderChosen(String slot) => _p.containsKey('reminder_$slot');
  bool reminderOn(String slot) => _p.getBool('reminder_$slot') ?? false;
  int reminderMinute(String slot) =>
      _p.getInt('reminderAt_$slot') ??
      (slot == 'morning' ? 6 * 60 + 30 : 21 * 60 + 30);
  Future<void> saveReminder(String slot, bool on, int minuteOfDay) async {
    await _p.setBool('reminder_$slot', on);
    await _p.setInt('reminderAt_$slot', minuteOfDay);
  }

  int get lastUpdateCheck => _p.getInt('updateCheck') ?? 0;
  set lastUpdateCheck(int v) => _p.setInt('updateCheck', v);
  String? get knownRelease => _p.getString('knownRelease');
  set knownRelease(String? v) =>
      v == null ? _p.remove('knownRelease') : _p.setString('knownRelease', v);

  /// Also take the builds that are still being tried. Off until asked for.
  bool get beta => _p.getBool('beta') ?? false;
  set beta(bool v) => _setBool('beta', v);
  int get ranVersion => _p.getInt('ranVersion') ?? 0;
  set ranVersion(int v) => _p.setInt('ranVersion', v);
  int get updateHiddenUntil => _p.getInt('updateHidden') ?? 0;
  set updateHiddenUntil(int v) => _p.setInt('updateHidden', v);
}
