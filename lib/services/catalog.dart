import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import 'store.dart';

/// One of our apps in the shared catalogue (`catalog/apps.json`).
class FamilyApp {
  const FamilyApp(
    this.id,
    this.name,
    this.tagline,
    this.description,
    this.icon,
    this.screenshots,
    this.apk,
  );

  /// The Android package name.
  final String id;
  final String name, tagline, description, icon, apk;
  final List<String> screenshots;
}

class Catalog {
  const Catalog(this.publisher, this.about, this.apps);

  final String publisher, about;
  final List<FamilyApp> apps;

  /// Our own package is left out; every app shows the others.
  static const self = 'com.mithqal.app';

  /// The catalogue comes from the network, so download links must stay inside
  /// our own repositories and image paths inside the catalogue folder.
  static bool safePath(String p) =>
      RegExp(r'^(icons|shots)/[A-Za-z0-9_\-]+\.(png|jpg)$').hasMatch(p);

  static Catalog? parse(String raw) {
    try {
      final root = json.decode(raw) as Map<String, dynamic>;
      final publisher = root['publisher'] as Map<String, dynamic>;
      final apps = <FamilyApp>[];
      for (final a in root['apps'] as List) {
        final j = a as Map<String, dynamic>;
        final apk = Uri.parse(j['apk'] as String);
        if (j['visible'] == false ||
            j['id'] == self ||
            apk.scheme != 'https' ||
            apk.host != 'github.com' ||
            !apk.path.startsWith('/YahiaMohamad/')) {
          continue;
        }
        final icon = j['icon'] as String? ?? '';
        apps.add(
          FamilyApp(
            j['id'] as String,
            j['name'] as String,
            j['tagline'] as String? ?? '',
            j['description'] as String? ?? '',
            safePath(icon) ? icon : '',
            [
              for (final s in j['screenshots'] as List? ?? const [])
                if (safePath(s as String)) s,
            ],
            apk.toString(),
          ),
        );
      }
      return Catalog(
        publisher['name'] as String? ?? '',
        publisher['about'] as String? ?? '',
        apps,
      );
    } catch (_) {
      return null;
    }
  }
}

/// The catalogue is read from the net and kept, with a copy inside the app for
/// when there is no network.
class CatalogRepo {
  /// The shared repository of our apps' names, pictures and links.
  static const base =
      'https://raw.githubusercontent.com/YahiaMohamad/android-apps/main/';

  static Directory get _cache =>
      Directory('${Directory.systemTemp.path}/catalog');

  /// Last downloaded copy, else the bundled one.
  static Future<Catalog?> local() async {
    final saved = Store.instance.catalog;
    if (saved != null) {
      final parsed = Catalog.parse(saved);
      if (parsed != null) return parsed;
    }
    return Catalog.parse(
      await rootBundle.loadString('assets/catalog/apps.json'),
    );
  }

  static Future<Catalog?> refresh() async {
    final bytes = await _get('apps.json');
    if (bytes == null) return null;
    final raw = utf8.decode(bytes, allowMalformed: true);
    final parsed = Catalog.parse(raw);
    if (parsed != null) Store.instance.catalog = raw;
    return parsed;
  }

  /// A small text file from the shared repository, null when offline.
  static Future<String?> text(String path) async {
    final bytes = await _get(path);
    return bytes == null ? null : utf8.decode(bytes, allowMalformed: true);
  }

  static File? cached(String path) {
    final f = File('${_cache.path}/$path');
    return f.existsSync() ? f : null;
  }

  static Future<bool> fetchImage(String path) async {
    final bytes = await _get(path);
    if (bytes == null) return false;
    try {
      final f = File('${_cache.path}/$path');
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(bytes);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  static Future<List<int>?> _get(String path) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(Uri.parse('$base$path'));
      final response = await request.close();
      if (response.statusCode != 200) return null;
      final out = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 15))) {
        out.addAll(chunk);
        if (out.length > 2 * 1024 * 1024) return null;
      }
      return out;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
