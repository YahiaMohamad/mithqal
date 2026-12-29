import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'platform.dart';
import 'store.dart';

/// Status code and body of one POST or PATCH.
typedef Transport =
    Future<(int, String)> Function(
      String method,
      Uri url,
      String body,
      Map<String, String> headers,
    );

/// Usage counters and feedback, sent to the `yahia-insider` project over REST
/// with an anonymous account. Counted on the phone, sent when there is a net.
/// No names and no content. The shape is shared by our apps (family.md §2-ب).
class Insider {
  Insider._();
  static final instance = Insider._();

  static const app = 'mithqal';
  // A public client key, not a secret.
  static const _key = 'AIzaSyAae9Ez8L_84uFuBcewo6KubaSoK3RL7_o';
  static const _docs =
      'https://firestore.googleapis.com/v1/projects/'
      'yahia-insider/databases/(default)/documents';
  static const _dayPrefix = 'insider_day_';

  SharedPreferences? _p;
  Transport _transport = _http;
  Directory? _queue;
  int _version = 0;
  String _device = '';
  String _phone = '';

  /// The screens open now; the last one is on top.
  final _screens = <(Object, String)>[];
  DateTime? _since, _leftAt;
  String? _token;
  DateTime _tokenUntil = DateTime(0);
  Future<void>? _sending;
  bool _again = false;

  /// Everything is a no-op until this runs.
  Future<void> init({
    Transport? transport,
    String? filesDir,
    int? version,
    String? device,
  }) async {
    final p = await SharedPreferences.getInstance();
    _transport = transport ?? _http;
    final dir = filesDir ?? await Native.filesDir();
    _queue = dir == null ? null : Directory('$dir/feedback');
    _version = version ?? await Native.versionCode();
    _device = device ?? await Native.device();
    _screens.clear();
    _since = _leftAt = null;
    _token = null;
    _p = p;
    final last = p.getInt('insider_version') ?? 0;
    if (last != _version) {
      p.setInt('insider_version', _version);
      if (last != 0) count('update_installed');
    }
  }

  static String _date() => clock().toIso8601String().substring(0, 10);

  void _edit(void Function(Map<String, dynamic>) change) {
    final p = _p;
    if (p == null) return;
    final key = '$_dayPrefix${_date()}';
    final raw = p.getString(key);
    final day = raw == null
        ? <String, dynamic>{'seconds': 0, 'screens': {}, 'counts': {}}
        : json.decode(raw) as Map<String, dynamic>;
    change(day);
    day['dirty'] = true;
    day['stamp'] = (day['stamp'] as int? ?? 0) + 1;
    p.setString(key, json.encode(day));
  }

  void count(String name) => _edit((day) {
    final counts = day['counts'] as Map;
    counts[name] = (counts[name] as int? ?? 0) + 1;
  });

  /// The signed-in email, or empty. Only its hash is kept.
  void user(String email) {
    final clean = email.trim().toLowerCase();
    _p?.setString(
      'insider_user',
      clean.isEmpty
          ? ''
          : sha256.convert(utf8.encode('yahia-insider:$clean')).toString(),
    );
  }

  void _tick() {
    final since = _since;
    if (since == null) return;
    final seconds = clock().difference(since).inSeconds;
    if (seconds <= 0) return;
    _since = since.add(Duration(seconds: seconds));
    final screen = _screens.isEmpty ? 'main' : _screens.last.$2;
    _edit((day) {
      day['seconds'] = (day['seconds'] as int) + seconds;
      final screens = day['screens'] as Map;
      screens[screen] = (screens[screen] as int? ?? 0) + seconds;
    });
  }

  void enter(Object owner, String screen) {
    _tick();
    _screens.add((owner, screen));
  }

  void leave(Object owner) {
    _tick();
    _screens.removeWhere((s) => identical(s.$1, owner));
  }

  /// The app came to the front.
  void start() {
    if (_p == null || _since != null) return;
    final now = clock();
    _since = now;
    // Coming straight back is not a new opening.
    final left = _leftAt;
    if (left == null || now.difference(left).inSeconds > 30) count('open');
    flush();
  }

  void stop() {
    if (_since == null) return;
    _tick();
    _since = null;
    _leftAt = clock();
    flush();
  }

  /// Kept on the phone first, so it survives having no net.
  bool feedback({
    required String type,
    required String text,
    String email = '',
    String image = '',
  }) {
    final queue = _queue;
    if (_p == null || queue == null) return false;
    String cut(String s, int n) => s.length <= n ? s : s.substring(0, n);
    final doc = <String, Object>{
      'app': app,
      'version': _version,
      'type': type,
      'text': cut(text, 4000),
      'email': cut(email, 200),
      'image': image,
      'device': cut(_device, 100),
      'createdAt': clock().millisecondsSinceEpoch,
    };
    try {
      queue.createSync(recursive: true);
      File('${queue.path}/${_uuid()}.json').writeAsStringSync(json.encode(doc));
    } on FileSystemException {
      return false;
    }
    count('feedback_sent');
    flush();
    return true;
  }

  static String _uuid() {
    final r = Random.secure();
    return List.generate(
      16,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  /// Sends what is waiting. Failures stay for next time.
  Future<void> flush() {
    if (_p == null) return Future.value();
    if (_sending != null) {
      _again = true;
      return _sending!;
    }
    return _sending = () async {
      do {
        _again = false;
        try {
          await _sendFeedback();
        } catch (_) {}
        try {
          await _sendDays();
        } catch (_) {}
      } while (_again);
      _sending = null;
    }();
  }

  /// Anonymous account: (token, id of this install).
  Future<(String, String)> _signIn() async {
    final p = _p!;
    final uid = p.getString('insider_uid');
    if (_token != null && uid != null && clock().isBefore(_tokenUntil)) {
      return (_token!, uid);
    }
    final refresh = p.getString('insider_refresh');
    if (refresh != null) {
      final (code, body) = await _transport(
        'POST',
        Uri.parse('https://securetoken.googleapis.com/v1/token?key=$_key'),
        'grant_type=refresh_token&refresh_token='
            '${Uri.encodeQueryComponent(refresh)}',
        {'Content-Type': 'application/x-www-form-urlencoded'},
      );
      if (code == 200) {
        final o = json.decode(body) as Map<String, dynamic>;
        return _remember(o['id_token'], o['refresh_token'], o['user_id']);
      }
      // 400: the anonymous account was deleted, so make a new one.
      if (code != 400) throw HttpException('token $code');
    }
    final (code, body) = await _transport(
      'POST',
      Uri.parse(
        'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$_key',
      ),
      '{"returnSecureToken":true}',
      {'Content-Type': 'application/json'},
    );
    if (code != 200) throw HttpException('signUp $code');
    final o = json.decode(body) as Map<String, dynamic>;
    return _remember(o['idToken'], o['refreshToken'], o['localId']);
  }

  (String, String) _remember(String token, String refresh, String uid) {
    _token = token;
    _tokenUntil = clock().add(const Duration(minutes: 50));
    _p!.setString('insider_refresh', refresh);
    _p!.setString('insider_uid', uid);
    return (token, uid);
  }

  static Map<String, Object> _value(Object? v) => switch (v) {
    bool b => {'booleanValue': b},
    int n => {'integerValue': '$n'},
    Map m => {'mapValue': _fields(m)},
    _ => {'stringValue': '$v'},
  };

  static Map<String, Object> _fields(Map<dynamic, dynamic> m) => {
    'fields': {for (final e in m.entries) '${e.key}': _value(e.value)},
  };

  Future<int> _write(String method, String path, Map doc, String token) async {
    final (code, _) = await _transport(
      method,
      Uri.parse('$_docs/$path'),
      json.encode(_fields(doc)),
      {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
    );
    return code;
  }

  List<String> _dayKeys() =>
      _p!.getKeys().where((k) => k.startsWith(_dayPrefix)).toList()..sort();

  Future<void> _sendDays() async {
    final p = _p!;
    for (final key in _dayKeys()) {
      final raw = p.getString(key);
      if (raw == null) continue;
      final day = json.decode(raw) as Map<String, dynamic>;
      if (day['dirty'] != true) continue;
      final (token, uid) = await _signIn();
      final date = key.substring(_dayPrefix.length);
      final counts = day['counts'] as Map;
      final seconds = day['seconds'] as int;
      if (_phone.isEmpty) _phone = await Native.phoneId();
      final path = 'usage/${app}_${date}_$uid';
      final doc = <String, Object?>{
        'app': app,
        'date': date,
        'uid': uid,
        'user': p.getString('insider_user') ?? '',
        'version': _version,
        'seconds': seconds,
        // Active: a minute in the app, or a dhikr finished.
        'active': seconds >= 60 || counts.containsKey('forsa_done'),
        'screens': day['screens'],
        'counts': counts,
        'updatedAt': clock().millisecondsSinceEpoch,
      };
      final phone = {
        if (_phone.isNotEmpty) 'did': _phone,
        if (_device.isNotEmpty)
          'device': _device.substring(0, min(100, _device.length)),
      };
      var code = await _write('PATCH', path, {...doc, ...phone}, token);
      // Older rules refuse the phone fields; the numbers still have to arrive.
      if (code == 403) code = await _write('PATCH', path, doc, token);
      if (code == 200) _sent(key, day['stamp'] as int);
    }
    final old = _dayKeys();
    for (var i = 0; i < old.length - 90; i++) {
      p.remove(old[i]);
    }
  }

  void _sent(String key, int stamp) {
    final raw = _p!.getString(key);
    if (raw == null) return;
    final day = json.decode(raw) as Map<String, dynamic>;
    if (day['stamp'] != stamp) return; // Changed while sending.
    if (key != '$_dayPrefix${_date()}') {
      _p!.remove(key);
    } else {
      _p!.setString(key, json.encode(day..['dirty'] = false));
    }
  }

  Future<void> _sendFeedback() async {
    final queue = _queue;
    if (queue == null || !queue.existsSync()) return;
    for (final file in queue.listSync().whereType<File>()) {
      final Map<String, dynamic> doc;
      try {
        doc = json.decode(file.readAsStringSync()) as Map<String, dynamic>;
      } on FormatException {
        file.deleteSync(); // Half written; it would block the rest.
        continue;
      }
      final (token, _) = await _signIn();
      final id = file.uri.pathSegments.last.replaceAll('.json', '');
      final code = await _write('POST', 'feedback?documentId=$id', doc, token);
      // 409: it arrived the first time.
      if (code == 200 || code == 409) file.deleteSync();
    }
  }

  static Future<(int, String)> _http(
    String method,
    Uri url,
    String body,
    Map<String, String> headers,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.openUrl(method, url);
      headers.forEach(request.headers.set);
      request.add(utf8.encode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 30));
      return (response.statusCode, text);
    } finally {
      client.close(force: true);
    }
  }
}

/// Counts the time spent while [child] is the screen on top.
class TrackScreen extends StatefulWidget {
  const TrackScreen(this.name, {super.key, required this.child});

  final String name;
  final Widget child;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  @override
  void initState() {
    super.initState();
    Insider.instance.enter(this, widget.name);
  }

  @override
  void dispose() {
    Insider.instance.leave(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
