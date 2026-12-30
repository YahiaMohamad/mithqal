import 'package:flutter/material.dart';

import '../services/insider.dart';
import '../services/niyyat.dart';
import '../services/nudges.dart';
import '../services/occasions.dart';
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

/// Everything about the person, then the reminders: one place for all of it.
class HabitsScreen extends StatefulWidget {
  const HabitsScreen({super.key, this.open});

  /// The section to show already unfolded: `me` or `work`.
  final String? open;

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen>
    with WidgetsBindingObserver {
  List<Place> _places = const [];
  bool _fine = false, _background = false, _busy = false;
  bool _battery = false;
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
      _battery = state?['battery'] == true;
      _places = places;
    });
  }

  Future<bool> _ask(String title, String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowAlignment: OverflowBarAlignment.center,
          actionsOverflowDirection: VerticalDirection.up,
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

  /// Adds a lesson, or edits the one at [index].
  Future<void> _lesson([int? index]) async {
    final lesson = await showDialog<Lesson>(
      context: context,
      builder: (_) => _LessonDialog([
        for (final p in _places)
          if (p.type == 'mosque') p.name,
      ], index == null ? null : Lesson.parse(_store.lessons[index])),
    );
    if (lesson == null) return;
    final all = [..._store.lessons];
    index == null ? all.add(lesson.encode()) : all[index] = lesson.encode();
    _store.lessons = all;
    if (index == null) Insider.instance.count('lesson_add');
    await Native.requestNotifications();
  }

  /// A section that stays folded until wanted, with what it holds under it.
  Widget _section(
    String title,
    String under,
    IconData icon,
    List<Widget> children, {
    bool open = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SoftCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        initiallyExpanded: open,
        leading: Icon(icon),
        title: Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          under,
          style: TextStyle(fontSize: 13, color: context.colors.muted),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _group(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: context.colors.muted,
      ),
    ),
  );

  Future<void> _addKin() async {
    final kin = await showDialog<Kin>(
      context: context,
      builder: (_) => const _KinDialog(),
    );
    if (kin == null) return;
    _store.kin = [..._store.kin, kin.encode()];
    Insider.instance.count('kin_add');
    await Native.requestNotifications();
  }

  Widget _ask2(String title, String under, String name) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(under),
    value: _store.reminds(name),
    onChanged: (on) async {
      _store.setReminds(name, on);
      if (on) await Native.requestNotifications();
    },
  );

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
      appBar: AppBar(titleSpacing: 0, title: const Text('بياناتي وإعداداتي')),
      body: ValueListenableBuilder(
        valueListenable: Store.revision,
        builder: (context, _, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _group('بياناتي (كلها اختيارية وبتفضل على موبايلك)'),
            _section('أنا', 'أخ ولا أخت، السن، وأهلي', Icons.person_outline, [
              const AboutForm(),
            ], open: widget.open == 'me'),
            _section('أماكني', 'البيت والمساجد', Icons.place_outlined, [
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
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('متابعة في أوقات الصلاة'),
                  subtitle: const Text(
                    'يتابع مكانك حوالين الأذان وأول وآخر شغلك بس. الإشعار الثابت بيظهر في الوقت ده.',
                  ),
                  value: _store.nudge('live'),
                  onChanged: (v) => _store.setNudge('live', v),
                ),
                if (_store.nudge('live'))
                  TextButton(
                    onPressed: () => Native.channelSettings('places'),
                    child: const Text('اخفي الإشعار الثابت'),
                  ),
                if (!_battery)
                  OutlinedButton(
                    onPressed: Native.allowBattery,
                    child: const Text('ما تخليش الموبايل يقفل مِثقال'),
                  ),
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
            _section('نومي', 'بتنام امتى', Icons.bedtime_outlined, [
              _switch('فكرني قبل النوم', _store.sleepAt != null, _setSleep),
              if (_store.sleepAt case final t?)
                TextButton(
                  onPressed: () => _setSleep(true),
                  child: Text('بنام ${_time(context, t)} · غيّر'),
                ),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('نبهني أول التلت الأخير'),
                subtitle: const Text(
                  'إشعار قبل الفجر بكام ساعة. اقفله لو بيصحيك.',
                ),
                value: _store.lastThirdNotice,
                onChanged: (on) async {
                  _store.lastThirdNotice = on;
                  if (on) await Native.requestNotifications();
                },
              ),
            ]),
            _section('شغلي', 'المهنة والمواعيد', Icons.work_outline, [
              const Text('شغال إيه؟ عشان نزوّدك بنية تخصه.'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (key, label, _) in jobNiyyat)
                    ChoiceChip(
                      label: Text(label),
                      selected: _store.job == key,
                      onSelected: (on) {
                        if (on) Insider.instance.count('job_set');
                        _store.job = on ? key : null;
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _switch(
                'فكرني بنيتي وأنا في الشغل',
                _store.workAt != null,
                _setWork,
              ),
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
            ], open: widget.open == 'work'),
            _section('دروسي', 'دروس عايز تحضرها', Icons.menu_book_outlined, [
              for (final (i, raw) in _store.lessons.indexed)
                Builder(
                  builder: (context) {
                    final l = Lesson.parse(raw);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.name),
                      subtitle: Text(
                        '${_days[l.weekday]} · '
                        '${lessonAfter[l.after] ?? _time(context, l.minute)}'
                        '${l.place == null ? '' : ' · ${l.place}'}'
                        '\nدوس للتعديل',
                      ),
                      onTap: () => _lesson(i),
                      trailing: IconButton(
                        tooltip: 'امسح',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            _store.lessons = [..._store.lessons]..removeAt(i),
                      ),
                    );
                  },
                ),
              OutlinedButton(onPressed: _lesson, child: const Text('ضيف درس')),
            ]),
            _section('صلة الرحم', 'ناس عايز تسأل عليهم', Icons.people_outline, [
              for (final (i, raw) in _store.kin.indexed)
                Builder(
                  builder: (context) {
                    final k = Kin.parse(raw);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(k.name),
                      subtitle: k.phone.isEmpty ? null : Text(k.phone),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (k.phone.isNotEmpty)
                            IconButton(
                              tooltip: 'اتصل',
                              icon: const Icon(Icons.call),
                              onPressed: () => Native.openUrl('tel:${k.phone}'),
                            ),
                          IconButton(
                            tooltip: 'امسح',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () =>
                                _store.kin = [..._store.kin]..removeAt(i),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              OutlinedButton(onPressed: _addKin, child: const Text('ضيف حد')),
              if (_store.kin.isNotEmpty)
                _switch(
                  'فكرني كل جمعة بواحد منهم',
                  _store.nudge('kin'),
                  (v) => _store.setNudge('kin', v),
                ),
            ]),
            _group('تذكيرات تانية'),
            _card('الجمعة والصيام', 'اقفل اللي مش عايزه.', [
              _ask2('الجمعة', 'الكهف الصبح، وآخر ساعة قبل المغرب.', 'friday'),
              _ask2('الاثنين والخميس', 'من بالليل.', 'fastWeekly'),
              _ask2(
                'الأيام البيض وعرفة وعاشوراء',
                'بالحساب الفلكي، اتأكد من الرؤية.',
                'fastMonthly',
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
            _card('أذكار الصباح والمساء', 'تذكير تفتح بيه التطبيق.', [
              const AzkarReminders(),
            ]),
            if (_store.showWeak case final weak?)
              _card('المرويّات الضعيفة', 'ضعفها خفيف، وبتتعلّم بكلمة «رُوي».', [
                _switch('اعرضها لي', weak, (on) => _store.showWeak = on),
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
  const _LessonDialog(this.mosques, this.old);

  final List<String> mosques;
  final Lesson? old;

  @override
  State<_LessonDialog> createState() => _LessonDialogState();
}

class _LessonDialogState extends State<_LessonDialog> {
  late final _name = TextEditingController(text: widget.old?.name);
  late int _day = widget.old?.weekday ?? 6;
  late int _minute = widget.old?.minute ?? 18 * 60;
  late String? _place = widget.old?.place;

  /// Null means by the clock.
  late String? _after = widget.old == null ? 'asr' : widget.old!.after;

  /// The saved mosques, and the lesson's own if it was renamed since.
  late final _mosques = {...widget.mosques, ?widget.old?.place};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.old == null ? 'درس جديد' : 'عدّل الدرس'),
    scrollable: true,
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
        if (_mosques.isNotEmpty)
          DropdownButton<String?>(
            isExpanded: true,
            value: _place,
            items: [
              const DropdownMenuItem(child: Text('من غير مسجد معين')),
              for (final m in _mosques)
                DropdownMenuItem(value: m, child: Text(m)),
            ],
            onChanged: (v) => setState(() => _place = v),
          ),
        DropdownButton<String?>(
          isExpanded: true,
          value: _after,
          items: [
            for (final MapEntry(:key, :value) in lessonAfter.entries)
              DropdownMenuItem(value: key, child: Text(value)),
            const DropdownMenuItem(child: Text('بساعة معينة')),
          ],
          onChanged: (v) => setState(() => _after = v),
        ),
        if (_after == null)
          TextButton(
            onPressed: () async {
              final t = await _pickTime(context, _minute);
              if (t != null) setState(() => _minute = t);
            },
            child: Text('الساعة ${_time(context, _minute)} · غيّر'),
          ),
        const SizedBox(height: 8),
        Text(
          _after == null ? 'هنفكرك قبله بساعة.' : 'هنفكرك مع أذان الصلاة دي.',
          style: TextStyle(fontSize: 13, color: context.colors.muted),
        ),
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actionsOverflowAlignment: OverflowBarAlignment.center,
    actionsOverflowDirection: VerticalDirection.up,
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () {
          final name = _name.text.trim();
          if (name.isEmpty) return;
          Navigator.pop(context, Lesson(name, _day, _minute, _place, _after));
        },
        child: Text(widget.old == null ? 'ضيفه' : 'احفظ'),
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
    actionsAlignment: MainAxisAlignment.center,
    actionsOverflowAlignment: OverflowBarAlignment.center,
    actionsOverflowDirection: VerticalDirection.up,
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(context, _name.text),
        child: const Text('تمام'),
      ),
    ],
  );
}

class _KinDialog extends StatefulWidget {
  const _KinDialog();

  @override
  State<_KinDialog> createState() => _KinDialogState();
}

class _KinDialogState extends State<_KinDialog> {
  final _name = TextEditingController(), _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('تسأل على مين؟'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'الاسم'),
        ),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'الرقم (لو حابب)'),
        ),
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actionsOverflowAlignment: OverflowBarAlignment.center,
    actionsOverflowDirection: VerticalDirection.up,
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () {
          final name = _name.text.trim();
          if (name.isEmpty) return;
          final phone = _phone.text.replaceAll(RegExp(r'[^0-9+]'), '');
          Navigator.pop(context, Kin(name, phone));
        },
        child: const Text('ضيفه'),
      ),
    ],
  );
}
