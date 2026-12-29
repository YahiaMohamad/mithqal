import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    final today = dayOf();
    var n = 0;
    for (var d = 1; d <= today.day; d++) {
      n += doneOn(DateTime.utc(today.year, today.month, d)).length;
    }
    return n;
  }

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

  bool get onboarded => _p.getBool('onboarded') ?? false;
  set onboarded(bool v) => _p.setBool('onboarded', v);

  bool get signInAsked => _p.getBool('signInAsked') ?? false;
  set signInAsked(bool v) => _p.setBool('signInAsked', v);

  String? get catalog => _p.getString('catalog');
  set catalog(String? v) =>
      v == null ? _p.remove('catalog') : _p.setString('catalog', v);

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
  int get ranVersion => _p.getInt('ranVersion') ?? 0;
  set ranVersion(int v) => _p.setInt('ranVersion', v);
  int get updateHiddenUntil => _p.getInt('updateHidden') ?? 0;
  set updateHiddenUntil(int v) => _p.setInt('updateHidden', v);
}
