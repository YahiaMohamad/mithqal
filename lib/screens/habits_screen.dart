import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/nudges.dart';
import '../services/platform.dart';
import '../services/store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand.dart';
import 'about_screen.dart';
import 'publisher_screen.dart';
import 'reminders_sheet.dart';

const _days = {
  6: 'السبت',
  7: 'الأحد',
  1: 'الإثنين',
  2: 'التلات',
  3: 'الأربع',
  4: 'الخميس',
  5: 'الجمعة',
};

String _time(BuildContext context, int minute) =>
    TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);

Future<int?> _pickTime(BuildContext context, int initial) async {
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
  );
  return t == null ? null : t.hour * 60 + t.minute;
}

/// The one place for everything that can be set.
class HabitsScreen extends StatefulWidget {
  const HabitsScreen({super.key});

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen>
    with WidgetsBindingObserver {
  List<Place> _places = const [];
  bool _fine = false, _background = false, _busy = false;
  String? _note;

  Store get _store => Store.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the system settings, where "always" is chosen.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final state = await Native.locationState();
    final places = await Nudges.places();
    if (!mounted) return;
    if (_store.hasPlace != places.isNotEmpty) {
      _store.hasPlace = places.isNotEmpty;
    }
    setState(() {
      _fine = state?['fine'] == true;
      _background = state?['background'] == true;
      _places = places;
    });
  }

  Future<bool> _ask(String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('مش دلوقتي'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تمام'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _allowLocation() async {
    if (!_fine) {
      if (!await _ask(
        'المكان',
        'عشان نعرف البيت والمساجد ومواقيت الصلاة عندك. المكان بيفضل على موبايلك وما بيتبعتش لحد.',
      )) {
        return;
      }
      await Native.requestLocation(background: false);
      await _refresh();
      if (!_fine) return _blocked();
      await Native.requestNotifications();
    }
    if (_fine && !_background && mounted) {
      if (!await _ask(
        'طول الوقت',
        'عشان نكلمك وانت خارج من البيت والتطبيق مقفول، اختار «السماح طول الوقت» في الشاشة الجاية.',
      )) {
        return;
      }
      await Native.requestLocation(background: true);
      await _refresh();
      if (!_background) _blocked();
    }
  }

  void _blocked() {
    if (!mounted) return;
    setState(
      () => _note =
          'لو مفيش حاجة ظهرت: إعدادات الموبايل ← التطبيقات ← مِثقال ← الأذونات ← الموقع.',
    );
  }

  Future<void> _addPlace(String type) async {
    setState(() {
      _busy = true;
      _note = null;
    });
    final here = await Native.currentLocation();
    if (!mounted) return;
    if (here == null) {
      setState(() {
        _busy = false;
        _note = 'مش عارفين نحدد مكانك. افتح الـ GPS وجرّب تاني.';
      });
      return;
    }
    final id = '${clock().millisecondsSinceEpoch}';
    final mosques = _places.where((p) => p.type == 'mosque').length;
    var name = 'البيت';
    if (type == 'mosque') {
      name = await _askName('مسجد ${mosques + 1}') ?? 'مسجد ${mosques + 1}';
      if (!mounted) return;
    }
    final place = Place(
      id,
      type,
      name,
      (here['lat'] as num).toDouble(),
      (here['lng'] as num).toDouble(),
    );
    // One home; as many mosques as wanted.
    final list = [
      for (final p in _places)
        if (type != 'home' || p.type != 'home') p,
      place,
    ];
    await Nudges.savePlaces(list, inside: '$id:$type');
    _store.hasPlace = true;
    Insider.instance.count(type == 'home' ? 'place_home' : 'place_mosque');
    await Nudges.sync();
    await _refresh();
    if (mounted) setState(() => _busy = false);
  }

  Future<String?> _askName(String initial) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial),
    );
    final t = name?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  Future<void> _rename(Place place) async {
    final name = await _askName(place.name);
    if (name == null) return;
    await Nudges.savePlaces([
      for (final p in _places)
        p.id == place.id ? Place(p.id, p.type, name, p.lat, p.lng) : p,
    ]);
    await _refresh();
  }

  Future<void> _removePlace(Place place) async {
    final list = [
      for (final p in _places)
        if (p.id != place.id) p,
    ];
    await Nudges.savePlaces(list);
    _store.hasPlace = list.isNotEmpty;
    await Nudges.sync();
    await _refresh();
  }

  Future<void> _setSleep(bool on) async {
    if (!on) {
      _store.sleepAt = null;
      return;
    }
    final t = await _pickTime(context, _store.sleepAt ?? 23 * 60);
    if (t == null) return;
    _store.sleepAt = t;
    Insider.instance.count('sleep_set');
    await Native.requestNotifications();
  }

  Future<void> _setWork(bool on) async {
    if (!on) {
      _store.workAt = null;
      return;
    }
    final t = await _pickTime(context, _store.workAt ?? 9 * 60);
    if (t == null) return;
    _store.workAt = t;
    Insider.instance.count('work_set');
    await Native.requestNotifications();
  }

  Future<void> _addLesson() async {
    final lesson = await showDialog<Lesson>(
      context: context,
      builder: (_) => _LessonDialog([
        for (final p in _places)
          if (p.type == 'mosque') p.name,
      ]),
    );
    if (lesson == null) return;
    _store.lessons = [..._store.lessons, lesson.encode()];
    Insider.instance.count('lesson_add');
    await Native.requestNotifications();
  }

  Widget _card(String title, String under, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          Text(
            under,
            style: TextStyle(fontSize: 13, color: context.colors.muted),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );

  Widget _link(String title, IconData icon, Widget screen) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SoftCard(
      padding: const EdgeInsets.all(16),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => screen)),
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _switch(String title, bool value, ValueChanged<bool> changed) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        value: value,
        onChanged: changed,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: const Text('الإعدادات')),
      body: ValueListenableBuilder(
        valueListenable: Store.revision,
        builder: (context, _, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _link('عرّفنا عليك', Icons.person_outline, const AboutScreen()),
            _card('البيت والمساجد', 'دعاء الخروج والرجوع، و«انزل بدري».', [
              if (!_fine || !_background)
                FilledButton(
                  onPressed: _allowLocation,
                  child: Text(_fine ? 'خليه «طول الوقت»' : 'فعّل المكان'),
                ),
              if (_fine) ...[
                OutlinedButton(
                  onPressed: _busy ? null : () => _addPlace('home'),
                  child: const Text('أنا في البيت دلوقتي'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _addPlace('mosque'),
                  child: const Text('أنا في مسجد دلوقتي'),
                ),
              ],
              if (_busy) const LinearProgressIndicator(),
              if (_note != null) Text(_note!),
              for (final p in _places)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    p.type == 'home' ? Icons.home_outlined : Icons.mosque,
                  ),
                  title: Text(p.name),
                  subtitle: const Text('دوس لتغيير الاسم'),
                  onTap: () => _rename(p),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'على الخريطة',
                        icon: const Icon(Icons.map_outlined),
                        onPressed: () => Native.openUrl(
                          'geo:${p.lat},${p.lng}?q=${p.lat},${p.lng}'
                          '(${Uri.encodeComponent(p.name)})',
                        ),
                      ),
                      IconButton(
                        tooltip: 'امسح',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _removePlace(p),
                      ),
                    ],
                  ),
                ),
              if (_places.isNotEmpty) ...[
                _switch(
                  'دعاء الخروج والدخول',
                  _store.nudge('places'),
                  (v) => _store.setNudge('places', v),
                ),
                _switch(
                  'تذكير مع الأذان',
                  _store.nudge('adhan'),
                  (v) => _store.setNudge('adhan', v),
                ),
              ],
            ]),
            if (_store.showWeak case final weak?)
              _card('المرويّات الضعيفة', 'ضعفها خفيف، وبتتعلّم بكلمة «رُوي».', [
                _switch('اعرضها لي', weak, (on) => _store.showWeak = on),
              ]),
            _card('النوم', 'كل ليلة حاجة واحدة بفضلها، قبل نومك بتلت ساعة.', [
              _switch('فكرني قبل النوم', _store.sleepAt != null, _setSleep),
              if (_store.sleepAt case final t?)
                TextButton(
                  onPressed: () => _setSleep(true),
                  child: Text('بنام ${_time(context, t)} · غيّر'),
                ),
            ]),
            _card('الشغل', 'نية أول ما تبدأ، وكل ساعتين ونص لحد ما تخلص.', [
              _switch('جدد نيتي', _store.workAt != null, _setWork),
              if (_store.workAt case final t?) ...[
                TextButton(
                  onPressed: () => _setWork(true),
                  child: Text('ببدأ ${_time(context, t)} · غيّر'),
                ),
                TextButton(
                  onPressed: () async {
                    final end = await _pickTime(
                      context,
                      _store.workEnd ?? (t + 8 * 60) % (24 * 60),
                    );
                    if (end != null) _store.workEnd = end;
                  },
                  child: Text(
                    _store.workEnd == null
                        ? 'بتخلص امتى؟ عشان نفكرك على مدار الشغل'
                        : 'بخلص ${_time(context, _store.workEnd!)} · غيّر',
                  ),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final MapEntry(:key, :value) in _days.entries)
                      FilterChip(
                        label: Text(value),
                        selected: _store.workDays.contains(key),
                        onSelected: (on) {
                          final days = _store.workDays;
                          on ? days.add(key) : days.remove(key);
                          _store.workDays = days;
                        },
                      ),
                  ],
                ),
              ],
            ]),
            _card('دروسي', 'ضيف درس عايز تحضره، ونفكرك قبلها بساعة.', [
              for (final (i, raw) in _store.lessons.indexed)
                Builder(
                  builder: (context) {
                    final l = Lesson.parse(raw);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.name),
                      subtitle: Text(
                        '${_days[l.weekday]} · ${_time(context, l.minute)}'
                        '${l.place == null ? '' : ' · ${l.place}'}',
                      ),
                      trailing: IconButton(
                        tooltip: 'امسح',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            _store.lessons = [..._store.lessons]..removeAt(i),
                      ),
                    );
                  },
                ),
              OutlinedButton(
                onPressed: _addLesson,
                child: const Text('ضيف درس'),
              ),
            ]),
            _card('على مدار اليوم', 'مرة واحدة العصر: صدقة أو صلة أو ورد.', [
              _switch(
                'فكرني',
                _store.nudge('daily'),
                (v) => _store.setNudge('daily', v),
              ),
              if (_store.nudge('daily') && !Nudges.enabled(_store, _places))
                const Text('بيشتغل مع أول تذكير تفعّله فوق.'),
            ]),
            _card('الصبح وبالليل', 'تذكير تفتح بيه التطبيق.', [
              const DailyReminders(),
            ]),
            _link(
              'عن الناشر وتطبيقاتنا',
              Icons.info_outline,
              const TrackScreen('publisher', child: PublisherScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonDialog extends StatefulWidget {
  const _LessonDialog(this.mosques);

  final List<String> mosques;

  @override
  State<_LessonDialog> createState() => _LessonDialogState();
}

class _LessonDialogState extends State<_LessonDialog> {
  final _name = TextEditingController();
  int _day = 6, _minute = 18 * 60;
  String? _place;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('درس جديد'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'اسم الدرس'),
        ),
        DropdownButton<int>(
          isExpanded: true,
          value: _day,
          items: [
            for (final MapEntry(:key, :value) in _days.entries)
              DropdownMenuItem(value: key, child: Text(value)),
          ],
          onChanged: (v) => setState(() => _day = v!),
        ),
        if (widget.mosques.isNotEmpty)
          DropdownButton<String?>(
            isExpanded: true,
            value: _place,
            items: [
              const DropdownMenuItem(child: Text('من غير مسجد معين')),
              for (final m in widget.mosques)
                DropdownMenuItem(value: m, child: Text(m)),
            ],
            onChanged: (v) => setState(() => _place = v),
          ),
        TextButton(
          onPressed: () async {
            final t = await _pickTime(context, _minute);
            if (t != null) setState(() => _minute = t);
          },
          child: Text('الساعة ${_time(context, _minute)}'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () {
          final name = _name.text.trim();
          if (name.isEmpty) return;
          Navigator.pop(context, Lesson(name, _day, _minute, _place));
        },
        child: const Text('ضيفه'),
      ),
    ],
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.initial);

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('اسم المكان'),
    content: TextField(controller: _name, autofocus: true, maxLength: 40),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(context, _name.text),
        child: const Text('تمام'),
      ),
    ],
  );
}
