import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'family.dart';
import 'insider.dart';
import 'platform.dart';
import 'store.dart';

const releasesPage = 'https://github.com/YahiaMohamad/mithqal/releases/latest';

class Release {
  const Release(
    this.versionCode,
    this.versionName,
    this.url,
    this.sha256,
    this.notes,
    this.size,
  );

  final int versionCode, size;
  final String versionName, url, sha256, notes;

  /// Returns null for anything that is not a release of this repository.
  static Release? parse(String raw) {
    try {
      final j = json.decode(raw) as Map<String, dynamic>;
      final url = j['apkUrl'] as String;
      final u = Uri.parse(url);
      if (u.scheme != 'https' ||
          u.host != 'github.com' ||
          !u.path.startsWith('/YahiaMohamad/mithqal/')) {
        return null;
      }
      return Release(
        j['versionCode'] as int,
        j['versionName'] as String,
        url,
        j['sha256'] as String,
        (j['notes_ar'] as String? ?? '').trim(),
        j['sizeBytes'] as int? ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

const betaJson =
    'https://github.com/YahiaMohamad/mithqal/releases/download/beta/latest.json';

enum CheckResult { available, upToDate, offline }

enum UpdatePhase { none, available, downloading, ready, failed, noSpace }

class Updater extends ChangeNotifier {
  Updater._();
  static final instance = Updater._();

  UpdatePhase phase = UpdatePhase.none;
  Release? release;
  double progress = 0;
  String? _file;

  /// Set once after an update has been installed, for the home screen to say so.
  Release? justInstalled;

  /// Asks GitHub at most once an hour, unless [force]d by the person.
  /// Silent when offline.
  Future<CheckResult> check({bool force = false}) async {
    final store = Store.instance;
    final now = clock().millisecondsSinceEpoch;
    final current = await Native.versionCode();
    if (current == 0) return CheckResult.offline;
    var raw = store.knownRelease;
    _noteInstalled(current, raw == null ? null : Release.parse(raw));
    var reached = true;
    if (force ||
        now - store.lastUpdateCheck > const Duration(hours: 1).inMilliseconds) {
      var fetched = await _fetch('$releasesPage/download/latest.json');
      if (store.beta) {
        // Whichever is newer of the release and the build being tried.
        final trial = await _fetch(betaJson);
        if (trial != null &&
            (fetched == null ||
                Release.parse(trial)!.versionCode >
                    Release.parse(fetched)!.versionCode)) {
          fetched = trial;
        }
      }
      reached = fetched != null;
      if (fetched != null) {
        store.lastUpdateCheck = now;
        store.knownRelease = raw = fetched;
      }
    }
    final r = raw == null ? null : Release.parse(raw);
    if (r == null || r.versionCode <= current) {
      return reached ? CheckResult.upToDate : CheckResult.offline;
    }
    if (!force && now < store.updateHiddenUntil) return CheckResult.available;
    if (phase != UpdatePhase.none) return CheckResult.available;
    release = r;
    Insider.instance.count('update_shown');
    _set(UpdatePhase.available);
    return CheckResult.available;
  }

  /// [known] was saved before this run, so a match means it was just installed.
  void _noteInstalled(int current, Release? known) {
    final store = Store.instance;
    final ran = store.ranVersion;
    if (ran == current) return;
    store.ranVersion = current;
    final updated = ran != 0 ? current > ran : known?.versionCode == current;
    if (!updated) return;
    justInstalled = known?.versionCode == current
        ? known
        : Release(current, '', '', '', '', 0);
    notifyListeners();
  }

  Future<String?> _fetch(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) return null;
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      return Release.parse(body) == null ? null : body;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Joining or leaving the trial builds: what was known no longer holds.
  void setBeta(bool on) {
    Store.instance
      ..beta = on
      ..knownRelease = null
      ..lastUpdateCheck = 0
      ..updateHiddenUntil = 0;
    release = null;
    _set(UpdatePhase.none);
  }

  void later() {
    Store.instance.updateHiddenUntil = clock()
        .add(const Duration(days: 3))
        .millisecondsSinceEpoch;
    _set(UpdatePhase.none);
  }

  Future<void> download({bool retry = true}) async {
    final r = release;
    if (r == null || phase == UpdatePhase.downloading) return;
    if (retry) Insider.instance.count('update_tapped');
    progress = 0;
    _set(UpdatePhase.downloading);
    Native.channel.setMethodCallHandler(_onNative);
    try {
      _file = await Native.download(r.url, r.sha256, r.size);
      Insider.instance.count('update_downloaded');
      _set(UpdatePhase.ready);
      await install();
    } on PlatformException catch (e) {
      if (e.code == 'hash' && retry) {
        phase = UpdatePhase.available;
        return download(retry: false);
      }
      Insider.instance.count('update_failed');
      _set(e.code == 'space' ? UpdatePhase.noSpace : UpdatePhase.failed);
    } catch (_) {
      Insider.instance.count('update_failed');
      _set(UpdatePhase.failed);
    }
  }

  Future<void> install() async {
    if (_file != null) await Native.install(_file!);
  }

  Future<dynamic> _onNative(MethodCall call) async {
    if (call.method == 'downloadProgress') {
      progress = (call.arguments as num).toDouble();
      notifyListeners();
    } else if (call.method == 'familyProgress') {
      final args = call.arguments as Map;
      FamilyInstaller.instance.onProgress(
        args['id'] as String,
        (args['progress'] as num).toDouble(),
      );
    } else {
      await onOtherCall?.call(call);
    }
  }

  /// Other native-to-Dart calls (opening a category) share the channel.
  Future<void> Function(MethodCall call)? onOtherCall;

  void listen() => Native.channel.setMethodCallHandler(_onNative);

  void _set(UpdatePhase p) {
    phase = p;
    notifyListeners();
  }

  @visibleForTesting
  void debugSet(UpdatePhase p, [Release? r, double value = 0]) {
    release = r ?? release;
    progress = value;
    _set(p);
  }
}
