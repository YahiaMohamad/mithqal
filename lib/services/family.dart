import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'catalog.dart';
import 'platform.dart';
import 'store.dart';

/// The latest release of one of our apps, from `versions.json`.
class FamilyRelease {
  const FamilyRelease(this.versionCode, this.url, this.sha256, this.size);

  final int versionCode, size;
  final String url, sha256;

  /// Keyed by package name; entries that are not ours are dropped.
  static Map<String, FamilyRelease> parse(String? raw) {
    final out = <String, FamilyRelease>{};
    try {
      final root = json.decode(raw ?? '') as Map<String, dynamic>;
      for (final e in root.entries) {
        final j = e.value;
        if (j is! Map) continue;
        final code = j['versionCode'], url = j['url'], hash = j['sha256'];
        final size = j['size'];
        if (code is! int ||
            url is! String ||
            !url.startsWith('https://github.com/YahiaMohamad/') ||
            hash is! String ||
            !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(hash)) {
          continue;
        }
        out[e.key] = FamilyRelease(code, url, hash, size is int ? size : 0);
      }
    } on FormatException {
      return {};
    } on TypeError {
      return {};
    }
    return out;
  }

  static Future<Map<String, FamilyRelease>> local() async =>
      parse(Store.instance.versions);

  /// Null when offline, so what was saved stays.
  static Future<Map<String, FamilyRelease>?> refresh() async {
    final raw = await CatalogRepo.text('versions.json');
    if (raw == null) return null;
    final parsed = parse(raw);
    if (parsed.isEmpty) return null;
    Store.instance.versions = raw;
    return parsed;
  }
}

enum CardAction { download, update, open }

CardAction cardAction(int? installed, FamilyRelease? latest) {
  if (installed == null) return CardAction.download;
  return latest != null && installed < latest.versionCode
      ? CardAction.update
      : CardAction.open;
}

/// Downloads of our other apps. Kept outside the screen so leaving it does not
/// lose them.
class FamilyInstaller extends ChangeNotifier {
  FamilyInstaller._();
  static final instance = FamilyInstaller._();

  final _progress = <String, double>{};
  final _failed = <String>{};

  /// Null when [id] is not downloading.
  double? progress(String id) => _progress[id];
  bool failed(String id) => _failed.contains(id);

  void onProgress(String id, double value) {
    if (!_progress.containsKey(id)) return;
    _progress[id] = value;
    notifyListeners();
  }

  Future<void> start(String id, FamilyRelease r) async {
    if (_progress.containsKey(id)) return;
    _failed.remove(id);
    _progress[id] = 0;
    notifyListeners();
    try {
      final file = await Native.download(r.url, r.sha256, r.size, package: id);
      await Native.install(file);
    } catch (_) {
      _failed.add(id);
    }
    _progress.remove(id);
    notifyListeners();
  }
}
