import 'dart:convert';

import 'store.dart';

/// An intention, with what it rests on. Wording approved by Yahia
/// (project doc claude/mithqal-niyyat.md).
class Niyya {
  const Niyya(this.text, this.hadith, this.reference, {this.weak = false});

  final String text, hadith, reference;

  /// Lightly weak chain: shown only to who asked for it, and marked «رُوي».
  final bool weak;
}

/// Shown to everyone, whatever the job.
const generalNiyyat = [
  Niyya(
    'أصرف على أهل بيتي وأحتسبها',
    'إِذَا أَنْفَقَ الرَّجُلُ عَلَى أَهْلِهِ يَحْتَسِبُهَا فَهُوَ لَهُ صَدَقَةٌ',
    'البخاري 55',
  ),
  Niyya(
    'أبرّ أبويا وأمي',
    'وإن كان خرج يسعى على أبوين شيخين كبيرين فهو في سبيل الله',
    'الطبراني، ورجاله رجال الصحيح',
  ),
  Niyya(
    'أكفي ولادي',
    'إن كان خرج يسعى على ولده صغارًا فهو في سبيل الله',
    'الطبراني، ورجاله رجال الصحيح',
  ),
  Niyya(
    'أعفّ نفسي',
    'وإن كان خرج يسعى على نفسه يعفها فهو في سبيل الله',
    'الطبراني، ورجاله رجال الصحيح',
  ),
  Niyya(
    'آكل من عمل إيدي',
    'مَا أَكَلَ أَحَدٌ طَعَامًا قَطُّ خَيْرًا مِنْ أَنْ يَأْكُلَ مِنْ عَمَلِ يَدِهِ',
    'البخاري 2072',
  ),
  Niyya(
    'أساعد إخواتي يتعلموا، ويمكن أُرزق بسببهم',
    'لَعَلَّكَ تُرْزَقُ بِهِ',
    'الترمذي 2345',
  ),
  Niyya(
    'أقضي حاجة الناس، فيقضي ربنا حاجتي',
    'وَمَنْ كَانَ فِي حَاجَةِ أَخِيهِ كَانَ اللَّهُ فِي حَاجَتِهِ',
    'البخاري 2442',
  ),
  Niyya(
    'أستغنى بشغلي عن سؤال الناس',
    'لأَنْ يَأْخُذَ أَحَدُكُمْ حَبْلَهُ فَيَأْتِيَ بِحُزْمَةِ الْحَطَبِ عَلَى ظَهْرِهِ فَيَبِيعَهَا فَيَكُفَّ اللَّهُ بِهَا وَجْهَهُ، خَيْرٌ لَهُ مِنْ أَنْ يَسْأَلَ النَّاسَ أَعْطَوْهُ أَوْ مَنَعُوهُ',
    'البخاري 1471',
  ),
  Niyya(
    'أتقن شغلي عشان يبقى للمسلمين منتج قوي ينافس، ويغنيهم عن اللي يجرّهم للحرام',
    _strong,
    'مسلم 2664',
  ),
  Niyya(
    'أتقن شغلي عشان ربنا يحب كده',
    'إن الله يحب إذا عمل أحدكم عملا أن يتقنه',
    'صحيح الجامع 1880، حسنه الألباني',
  ),
  Niyya(
    'ما أدخّلش بيتي غير الحلال',
    'إِنَّ اللَّهَ طَيِّبٌ لاَ يَقْبَلُ إِلاَّ طَيِّبًا',
    'مسلم 1015',
  ),
  Niyya(
    'أتصدق من رزقي وتبقى إيدي هي العليا',
    'الْيَدُ الْعُلْيَا خَيْرٌ مِنَ الْيَدِ السُّفْلَى',
    'البخاري 1429',
  ),
  Niyya(
    'أوصل رحمي من رزقي',
    'مَنْ سَرَّهُ أَنْ يُبْسَطَ لَهُ فِي رِزْقِهِ، وَأَنْ يُنْسَأَ لَهُ فِي أَثَرِهِ، فَلْيَصِلْ رَحِمَهُ',
    'البخاري 5986',
  ),
  Niyya(
    'أسعى على أرملة أو مسكين',
    'السَّاعِي عَلَى الأَرْمَلَةِ وَالْمِسْكِينِ كَالْمُجَاهِدِ فِي سَبِيلِ اللَّهِ',
    'البخاري 5353',
  ),
  Niyya(
    'أكفل يتيم',
    'أَنَا وَكَافِلُ الْيَتِيمِ فِي الْجَنَّةِ هَكَذَا',
    'البخاري 5304',
  ),
  Niyya(
    'أجهّز نفسي للجواز وأعفّها',
    'ثَلاَثَةٌ حَقٌّ عَلَى اللَّهِ عَوْنُهُمُ: الْمُجَاهِدُ فِي سَبِيلِ اللَّهِ، وَالْمُكَاتَبُ الَّذِي يُرِيدُ الأَدَاءَ، وَالنَّاكِحُ الَّذِي يُرِيدُ الْعَفَافَ',
    'الترمذي 1655، حسن',
  ),
];

/// (key, chip label, its intention). Anyone else simply picks nothing.
const jobNiyyat = [
  (
    'medical',
    'طب وتمريض وصيدلة',
    Niyya(
      'أفرّج كربة مريض',
      'مَنْ نَفَّسَ عَنْ مُؤْمِنٍ كُرْبَةً مِنْ كُرَبِ الدُّنْيَا نَفَّسَ اللَّهُ عَنْهُ كُرْبَةً مِنْ كُرَبِ يَوْمِ الْقِيَامَةِ',
      'مسلم 2699',
    ),
  ),
  (
    'teacher',
    'تدريس',
    Niyya(
      'أعلّم الناس الخير',
      'إن الله وملائكته وأهل السموات والأرضين حتى النملة في جحرها وحتى الحوت ليصلون على معلم الناس الخير',
      'الترمذي 2685',
    ),
  ),
  (
    'trade',
    'تجارة وبيع',
    Niyya(
      'أبقى سمح في البيع والشرا',
      'رَحِمَ اللَّهُ رَجُلاً سَمْحًا إِذَا بَاعَ، وَإِذَا اشْتَرَى، وَإِذَا اقْتَضَى',
      'البخاري 2076',
    ),
  ),
  (
    'farming',
    'زراعة',
    Niyya(
      'كل أكلة من زرعي تبقى ليا صدقة',
      'مَا مِنْ مُسْلِمٍ يَغْرِسُ غَرْسًا، أَوْ يَزْرَعُ زَرْعًا، فَيَأْكُلُ مِنْهُ طَيْرٌ أَوْ إِنْسَانٌ أَوْ بَهِيمَةٌ، إِلاَّ كَانَ لَهُ بِهِ صَدَقَةٌ',
      'البخاري 2320',
    ),
  ),
  (
    'student',
    'طالب',
    Niyya('أتعلم عشان أنفع نفسي وأهلي والمسلمين', _strong, 'مسلم 2664'),
  ),
  (
    'home',
    'ست بيت',
    Niyya(
      'أطعم أهل بيتي وأحتسب',
      'إِذَا أَنْفَقَتِ الْمَرْأَةُ مِنْ طَعَامِ بَيْتِهَا غَيْرَ مُفْسِدَةٍ كَانَ لَهَا أَجْرُهَا بِمَا أَنْفَقَتْ',
      'البخاري 1425',
    ),
  ),
];

/// For anyone married. Approved by Yahia, like the rest of the family lists.
const coupleNiyyat = [
  Niyya(
    'أعفّ نفسي وشريك حياتي',
    'وَفِي بُضْعِ أَحَدِكُمْ صَدَقَةٌ',
    'مسلم 1006',
  ),
  Niyya(
    'نعين بعض على قيام الليل',
    'رَحِمَ الله رجلًا قام من الليل فصلى وأيقظ امرأته… ورحم الله امرأة قامت من الليل فصلت وأيقظت زوجها…',
    'أبو داود 1308',
  ),
  Niyya(
    'أقول الكلمة الحلوة في بيتي',
    'وَالْكَلِمَةُ الطَّيِّبَةُ صَدَقَةٌ',
    'مسلم 1009',
  ),
  Niyya(
    'أشوف الحلو قبل اللي مضايقني',
    'لا يَفْرَكْ مؤمنٌ مؤمنةً، إن كره منها خلقًا رضي منها آخر',
    'مسلم 1469',
  ),
];

/// For a husband.
const husbandNiyyat = [
  Niyya('أكون خير واحد مع أهل بيتي', 'خيركم خيركم لأهله', 'الترمذي 3895'),
  Niyya('أعاملها بالخير', 'اسْتَوْصُوا بِالنِّسَاءِ خَيْرًا', 'البخاري 5186'),
  Niyya(
    'حتى اللقمة أأكلهالها لله',
    'إنك لن تنفق نفقة تبتغي بها وجه الله إلا أُجرت عليها، حتى ما تجعل في فم امرأتك',
    'البخاري 56',
  ),
  Niyya('أساعد في البيت', 'كان يكون في مهنة أهله ﷺ', 'البخاري 676'),
];

/// For a wife.
const wifeNiyyat = [
  Niyya(
    'أحافظ على صلاتي وصيامي وعفتي وأطيعه بالمعروف',
    'إذا صلت المرأة خمسها، وصامت شهرها، وحفظت فرجها، وأطاعت زوجها، قيل لها: ادخلي الجنة من أي أبواب الجنة شئت',
    'ابن حبان 4163',
  ),
  Niyya(
    'أعيش وأموت وجوزي راضي عني',
    'أيما امرأة ماتت وزوجها عنها راضٍ دخلت الجنة',
    'الترمذي 1161، ضعّفه الألباني',
    weak: true,
  ),
];

/// For anyone with children.
const kidsNiyyat = [
  Niyya('أربي ولد صالح يدعيلي', '…أو ولد صالح يدعو له', 'مسلم 1631'),
  Niyya(
    'اللي بصرفه على عيالي أعظم أجرًا',
    '…أعظمها أجرًا الذي أنفقته على أهلك',
    'مسلم 995',
  ),
  Niyya(
    'أحسن تربية بناتي',
    'من ابتُلي من هذه البنات بشيء كنّ له سترًا من النار',
    'البخاري 1418',
  ),
  Niyya(
    'أعولهم لحد ما يكبروا',
    'من عال جاريتين حتى تبلغا جاء يوم القيامة أنا وهو. وضم أصابعه',
    'مسلم 2631',
  ),
  Niyya('أحضنهم وأبوسهم وأرحمهم', 'من لا يَرحم لا يُرحم', 'البخاري 5997'),
  Niyya('أعدل بينهم', 'فاتقوا الله واعدلوا بين أولادكم', 'البخاري 2587'),
  Niyya(
    'أعلمهم الصلاة بالراحة من بدري',
    'مروا أولادكم بالصلاة وهم أبناء سبع سنين',
    'أبو داود 495',
  ),
  Niyya(
    'دول أمانة وأنا مسؤول عنهم',
    'كلكم راعٍ وكلكم مسؤول عن رعيته',
    'البخاري 893',
  ),
  Niyya(
    'دعاؤهم واستغفارهم يرفعني بعد موتي',
    'إن الرجل لتُرفع درجته في الجنة… باستغفار ولدك لك',
    'ابن ماجه 3660',
  ),
  Niyya(
    'أعوّذهم كل يوم',
    'أعوذ بكلمات الله التامة من كل شيطان وهامة، ومن كل عين لامة',
    'البخاري 3371',
  ),
  Niyya(
    'أحسن أدبهم',
    'ما نحل والدٌ ولدًا من نَحْلٍ أفضل من أدب حسن',
    'الترمذي 1952، إسناده ضعيف',
    weak: true,
  ),
];

Niyya? niyyaOfJob(String? key) {
  for (final (k, _, n) in jobNiyyat) {
    if (k == key) return n;
  }
  return null;
}

/// Intentions for stepping out of the house.
const outNiyyat = [
  Niyya('أفشي السلام', 'أَفْشُوا السَّلاَمَ بَيْنَكُمْ', 'مسلم 54'),
  Niyya(
    'أميط الأذى عن الطريق',
    'وَأَدْنَاهَا إِمَاطَةُ الأَذَى عَنِ الطَّرِيقِ',
    'مسلم 35',
  ),
  Niyya(
    'أتبسّم في وش اللي أقابله',
    'تَبَسُّمُكَ فِي وَجْهِ أَخِيكَ لَكَ صَدَقَةٌ',
    'الترمذي 1956، حسن',
  ),
  Niyya(
    'لو قدرت أعدّي على مريض',
    'عَائِدُ الْمَرِيضِ فِي مَخْرَفَةِ الْجَنَّةِ حَتَّى يَرْجِعَ',
    'مسلم 2568',
  ),
];

/// What an intention is for, with its Arabic label.
const occasions = [
  ('work', 'في الشغل'),
  ('out', 'وانت نازل'),
  ('other', 'حاجة تانية'),
];

/// An intention the person wrote. No narration is attached to their words.
class OwnNiyya {
  const OwnNiyya(this.text, this.occasion);

  factory OwnNiyya.parse(String raw) {
    final j = json.decode(raw) as Map<String, dynamic>;
    return OwnNiyya(j['text'] as String, j['for'] as String);
  }

  final String text, occasion;

  String encode() => json.encode({'text': text, 'for': occasion});
}

const _birr = 'أبرّ أبويا وأمي';

const _strong =
    'الْمُؤْمِنُ الْقَوِيُّ خَيْرٌ وَأَحَبُّ إِلَى اللَّهِ مِنَ الْمُؤْمِنِ الضَّعِيفِ';

/// For a student, beside the one their chip carries.
const studyNiyyat = [
  Niyya(
    'أتقن مذاكرتي عشان ربنا يحب كده',
    'إن الله يحب إذا عمل أحدكم عملا أن يتقنه',
    'صحيح الجامع 1880، حسنه الألباني',
  ),
  Niyya(
    'أذاكر بجد عشان يبقى مننا ناس قوية تنافس، ومانبقاش عالة على غيرنا',
    _strong,
    'مسلم 2664',
  ),
  Niyya(
    'أساعد زمايلي، وربنا يساعدني',
    'وَاللَّهُ فِي عَوْنِ الْعَبْدِ مَا كَانَ الْعَبْدُ فِي عَوْنِ أَخِيهِ',
    'مسلم 2699',
  ),
];

/// Words once picked that have since been reworded.
const renamedNiyyat = {'ما يدخلش عليا غير الحلال': 'ما أدخّلش بيتي غير الحلال'};

/// The ready work intentions that can fit this person. Only what they told us
/// removes or rewrites one; an unanswered question assumes nothing.
/// [father] and [mother] are true while alive, false after death.
List<Niyya> workNiyyat({
  bool? married,
  bool? hasKids,
  bool minor = false,
  bool? father,
  bool? mother,
  bool student = false,
  bool female = false,
}) {
  if (student) return studyNiyyat;
  final dead = [if (father == false) 'أبويا', if (mother == false) 'أمي'];
  final living = father == false ? 'أبرّ أمي' : 'أبرّ أبويا';
  return [
    for (final n in generalNiyyat)
      if (n.text == _birr) ...[
        if (dead.isEmpty)
          n
        else if (dead.length == 1)
          Niyya(living, n.hadith, n.reference),
        if (dead.isNotEmpty)
          Niyya(
            'أدعي ل${dead.join(' و')} وأتصدق عن${dead.length == 2
                ? 'هم'
                : mother == false
                ? 'ها'
                : 'ه'}',
            'إِذَا مَاتَ الإِنْسَانُ انْقَطَعَ عَنْهُ عَمَلُهُ إِلاَّ مِنْ ثَلاَثَةٍ: إِلاَّ مِنْ صَدَقَةٍ جَارِيَةٍ، أَوْ عِلْمٍ يُنْتَفَعُ بِهِ، أَوْ وَلَدٍ صَالِحٍ يَدْعُو لَهُ',
            'مسلم 1631',
          ),
      ] else if (!((n.text == 'أكفي ولادي' && (minor || hasKids == false)) ||
          (n.text.startsWith('أجهّز نفسي للجواز') && female) ||
          (n.text.startsWith('أجهّز نفسي للجواز') &&
              (minor || married == true)) ||
          (n.text.startsWith('أصرف على أهل بيتي') && minor)))
        n,
  ];
}

/// One of the intentions the person picked or wrote for [occasion], a
/// different one each day. Null until they do: we never put one in their mouth.
/// [own] is the stored form of [OwnNiyya].
Niyya? todayNiyya(
  List<String> chosen,
  List<String> own, {
  String occasion = 'work',
  int? day,
  List<Niyya>? work,
}) {
  final ready = occasion == 'out'
      ? outNiyyat
      : [...work ?? generalNiyyat, for (final (_, _, n) in jobNiyyat) n];
  final mine = [
    for (final o in own.map(OwnNiyya.parse))
      if (o.occasion == occasion) Niyya(o.text, '', ''),
    for (final n in ready)
      if (chosen.contains(n.text)) n,
  ];
  if (mine.isEmpty) return null;
  final d =
      day ?? dayOf().millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  return mine[d % mine.length];
}
