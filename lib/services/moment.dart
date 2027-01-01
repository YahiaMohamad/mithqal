/// What the clock and the place say is worth doing right now.
class Moment {
  const Moment({
    this.label = '',
    this.titles = const [],
    this.prayed,
    this.adhkar,
  });

  /// A few words on why now, or empty.
  final String label;

  /// Opportunities that belong to this moment, best first.
  final List<String> titles;

  /// The prayer just finished, when its adhkar are due.
  final String? prayed;

  /// `morning` or `evening` while their time lasts.
  final String? adhkar;
}

const prayerNames = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

/// The sunnah prayed between the adhan and the iqama; none for the others.
const _before = {0: 'ركعتا الفجر', 1: 'السنن الرواتب', 2: 'أربع قبل العصر'};

/// When the last third of the night that ends at [fajr] begins; the night is
/// from [maghrib] to it.
DateTime lastThird(DateTime maghrib, DateTime fajr) =>
    fajr.subtract(fajr.difference(maghrib) ~/ 3);

/// [adhans] are today's five, [iqama] the minutes after each.
Moment momentAt(
  DateTime now,
  List<DateTime> adhans,
  List<int> iqama, {
  bool inMosque = false,
}) {
  DateTime after(int p, int extra) =>
      adhans[p].add(Duration(minutes: iqama[p] + extra));
  bool within(DateTime a, DateTime b) => !now.isBefore(a) && now.isBefore(b);

  final adhkar = within(after(0, 0), adhans[0].add(const Duration(hours: 5)))
      ? 'morning'
      : within(after(2, 0), adhans[4])
      ? 'evening'
      : null;
  // Last night's maghrib is today's, a day back: a minute out at most.
  final third = lastThird(
    adhans[3].subtract(const Duration(days: 1)),
    adhans[0],
  );
  if (within(third, adhans[0])) {
    return Moment(
      label: 'التلت الأخير من الليل',
      titles: const [
        'التلت الأخير من الليل',
        'الدعاء في السجود',
        'سيد الاستغفار',
        'الوتر',
      ],
      adhkar: adhkar,
    );
  }
  if (now.weekday == DateTime.friday &&
      within(adhans[3].subtract(const Duration(hours: 1)), adhans[3])) {
    return Moment(
      label: 'آخر ساعة في الجمعة',
      titles: const ['ساعة الإجابة يوم الجمعة', 'الصلاة على النبي ﷺ'],
      adhkar: adhkar,
    );
  }
  for (var p = 0; p < 5; p++) {
    if (within(adhans[p], after(p, 0))) {
      return Moment(
        label: inMosque
            ? 'مستنيين إقامة ${prayerNames[p]}'
            : 'أذّن ${prayerNames[p]}',
        titles: [
          if (!inMosque) 'بعد الأذان',
          if (_before[p] case final sunnah?) sunnah,
          'دعاء بين الأذان والإقامة',
          'الدعاء في السجود',
        ],
        adhkar: adhkar,
      );
    }
    if (within(after(p, 0), after(p, 40))) {
      return Moment(
        label: 'بعد ${prayerNames[p]}',
        prayed: prayerNames[p],
        adhkar: adhkar,
      );
    }
  }
  return Moment(
    label: inMosque ? 'وانت في المسجد' : '',
    titles: inMosque
        ? const ['داخل وخارج المسجد', 'الدعاء في السجود']
        : const [],
    adhkar: adhkar,
  );
}

/// The parts of the day [now] falls in: T last third, A between adhan and
/// iqama, F after fajr, D forenoon, Z noon, S asr, M maghrib, I night,
/// P just after a prayer, J Friday.
Set<String> slotsAt(
  DateTime now,
  List<DateTime> adhans,
  DateTime sunrise,
  List<int> iqama,
) {
  final third = lastThird(
    adhans[3].subtract(const Duration(days: 1)),
    adhans[0],
  );
  final forenoon = sunrise.add(const Duration(minutes: 20));
  final String part;
  if (now.isBefore(third)) {
    part = 'I';
  } else if (now.isBefore(adhans[0])) {
    part = 'T';
  } else if (now.isBefore(forenoon)) {
    part = 'F';
  } else if (now.isBefore(adhans[1])) {
    part = 'D';
  } else if (now.isBefore(adhans[2])) {
    part = 'Z';
  } else if (now.isBefore(adhans[3])) {
    part = 'S';
  } else if (now.isBefore(adhans[4])) {
    part = 'M';
  } else {
    part = 'I';
  }
  final out = {part};
  for (var p = 0; p < 5; p++) {
    final iq = adhans[p].add(Duration(minutes: iqama[p]));
    if (!now.isBefore(adhans[p]) && now.isBefore(iq)) out.add('A');
    if (!now.isBefore(iq) &&
        now.isBefore(iq.add(const Duration(minutes: 40)))) {
      out.add('P');
    }
  }
  if (now.weekday == DateTime.friday) out.add('J');
  return out;
}
