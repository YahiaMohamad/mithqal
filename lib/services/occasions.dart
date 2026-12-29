import 'dart:convert';

import 'package:hijri/hijri_calendar.dart';

/// Someone to keep in touch with. Kept on the phone only.
class Kin {
  const Kin(this.name, [this.phone = '']);

  factory Kin.parse(String raw) {
    final j = json.decode(raw) as Map<String, dynamic>;
    return Kin(j['name'] as String, j['phone'] as String? ?? '');
  }

  final String name, phone;

  String encode() => json.encode({'name': name, 'phone': phone});
}

/// Whose turn it is this week; weeks start on Friday.
Kin? kinOfWeek(List<String> all, DateTime now) {
  if (all.isEmpty) return null;
  final day =
      DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
  // Day 1 of the epoch was a Friday.
  return Kin.parse(all[((day - 1) ~/ 7) % all.length]);
}

const _threeDays =
    '«ثلاث من كل شهر ورمضان إلى رمضان فهذا صيام الدهر كله». (مسلم 1162)';
const _arafa =
    '«صيام يوم عرفة أحتسب على الله أن يكفر السنة التي قبله والسنة التي بعده». (مسلم 1162)';
const _ashura =
    '«صيام يوم عاشوراء أحتسب على الله أن يكفر السنة التي قبله». (مسلم 1162)';
const _mondayThursday =
    '«تُعرض الأعمال يوم الاثنين والخميس فأحب أن يُعرض عملي وأنا صائم». (الترمذي 747)';

/// The voluntary fast that [day] is, if any: a title and its narration.
/// [weekly] covers Monday and Thursday; [monthly] the white days, Arafa and
/// Ashura. The lunar date is the calculated one.
(String, String)? fastOn(
  DateTime day, {
  required bool weekly,
  required bool monthly,
}) {
  final h = HijriCalendar.fromDate(DateTime(day.year, day.month, day.day, 12));
  final m = h.hMonth, d = h.hDay;
  // Ramadan is its own fast; the two feasts and the days after Adha have none.
  if (m == 9 || (m == 10 && d == 1) || (m == 12 && d >= 10 && d <= 13)) {
    return null;
  }
  if (monthly) {
    if (m == 12 && d == 9) return ('يوم عرفة', _arafa);
    if (m == 1 && d == 10) return ('يوم عاشوراء', _ashura);
    if (d >= 13 && d <= 15) return ('الأيام البيض', _threeDays);
  }
  if (weekly &&
      (day.weekday == DateTime.monday || day.weekday == DateTime.thursday)) {
    return (
      day.weekday == DateTime.monday ? 'صيام الاثنين' : 'صيام الخميس',
      _mondayThursday,
    );
  }
  return null;
}
