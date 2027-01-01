import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import 'store.dart';

/// Something to read in full: what a notification opens.
class Passage {
  const Passage(this.title, this.who, this.text, this.ref, this.more);

  factory Passage.fromJson(Map<String, dynamic> j) => Passage(
    j['title'] as String? ?? '',
    j['who'] as String? ?? '',
    j['text'] as String,
    j['ref'] as String,
    [
      for (final m in j['more'] as List? ?? const [])
        ((m as List)[0] as String, m[1] as String),
    ],
  );

  final String title, who, text, ref;
  final List<(String, String)> more;

  String get shareText =>
      '$title\n\n${who.isEmpty ? '' : '$who: '}«$text»\n$ref\n\nمن تطبيق مِثقال';

  Passage titled(String t) => Passage(t, who, text, ref, more);

  Map<String, Object> toJson() => {
    'title': title,
    'who': who,
    'text': text,
    'ref': ref,
    'more': [
      for (final (a, b) in more) [a, b],
    ],
  };
}

const anchors = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];

/// A piece of advice said at a moment of the day.
class Tip {
  const Tip(this.id, this.anchor, this.offset, this.days, this.say, this.body);

  final String id, anchor;

  /// Minutes after [anchor]; negative is before it.
  final int offset;

  /// Weekdays as in [DateTime.weekday]; empty is every day.
  final List<int> days;
  final Map<String, String> say;
  final Passage body;

  /// What to call the person, or nothing if this is not for them.
  String sayTo(String? gender) => say[gender ?? 'n'] ?? say['n'] ?? '';
}

/// The words that can change without a new release. A copy ships inside the
/// app; a newer one is read from the repository and kept.
class Content {
  const Content(
    this.messages,
    this.prayers,
    this.women,
    this.dua,
    this.salat,
    this.tips,
    this.times,
    this.mosque, [
    this.intro = const [],
    this.footer = '',
  ]);

  final Map<String, Passage> messages;

  /// Per prayer, the keys of [messages] that take turns after its adhan.
  final List<List<String>> prayers;

  /// For someone who has not said he is a man: nothing about the mosque.
  final List<String> women;
  final Passage dua, salat;
  final List<Tip> tips;

  /// By opportunity title, the parts of the day it is offered on the home
  /// card, as the letters of [slotsAt].
  final Map<String, String> times;

  /// Keys of [messages] said to someone already at the mosque, taking turns.
  final List<String> mosque;

  /// The words of the introduction, (title, text): the welcome line first, then
  /// a pair per page. Empty or short keeps the ones written in the app.
  final List<(String, String)> intro;

  /// The line under the name verse on the home screen.
  final String footer;

  static List<(String, String)> _intro(dynamic v) {
    try {
      return [
        for (final p in v as List)
          ((p as Map)['title'] as String? ?? '', p['text'] as String),
      ];
    } catch (_) {
      return const [];
    }
  }

  static const url =
      'https://raw.githubusercontent.com/YahiaMohamad/mithqal/main/assets/data/content.json';

  /// Loaded by [load]; empty until then, and nothing is said from it.
  static Content? current;

  /// Null when any part of it is not as expected, so a bad file changes
  /// nothing.
  static Content? parse(String raw) {
    try {
      final j = json.decode(raw) as Map<String, dynamic>;
      final messages = {
        for (final e in (j['messages'] as Map<String, dynamic>).entries)
          e.key: Passage.fromJson(e.value as Map<String, dynamic>),
      };
      List<String> keys(dynamic v) {
        final list = (v as List).cast<String>();
        if (list.isEmpty || !list.every(messages.containsKey)) {
          throw const FormatException('unknown message');
        }
        return list.toList();
      }

      final prayers = j['prayers'] as Map<String, dynamic>;
      return Content(
        messages,
        [
          for (final p in const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'])
            keys(prayers[p]),
        ],
        keys(j['women']),
        Passage.fromJson(j['dua'] as Map<String, dynamic>),
        Passage.fromJson(j['salat'] as Map<String, dynamic>),
        [
          for (final t in j['tips'] as List)
            if (anchors.contains((t as Map<String, dynamic>)['anchor']))
              Tip(
                t['id'] as String,
                t['anchor'] as String,
                t['offset'] as int,
                (t['days'] as List? ?? const []).cast<int>().toList(),
                (t['say'] as Map<String, dynamic>).cast<String, String>(),
                Passage.fromJson(t),
              ),
        ],
        (j['times'] as Map<String, dynamic>).cast<String, String>(),
        keys(j['mosque']),
        _intro(j['intro']),
        j['footer'] is String ? j['footer'] as String : '',
      );
    } catch (_) {
      return null;
    }
  }

  static Future<Content> load() async {
    final saved = Store.instance.content;
    return current =
        (saved == null ? null : parse(saved)) ??
        parse(await rootBundle.loadString('assets/data/content.json'))!;
  }

  /// Asks at most once an hour; silent when offline. True when it changed.
  static Future<bool> refresh({bool force = false}) async {
    final store = Store.instance;
    final now = clock().millisecondsSinceEpoch;
    if (!force &&
        now - store.lastContentCheck <
            const Duration(hours: 1).inMilliseconds) {
      return false;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) return false;
      final raw = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      final parsed = raw.length > 500000 ? null : parse(raw);
      if (parsed == null) return false;
      store.lastContentCheck = now;
      if (raw == store.content) return false;
      store.content = raw;
      current = parsed;
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
