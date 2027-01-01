import 'package:flutter/services.dart';

/// Thin wrapper over the Kotlin side. Every call is safe when there is no
/// native side (tests, or an OS that refuses): it just does nothing.
class Native {
  static const channel = MethodChannel('mithqal/native');

  static Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<String?> takeLaunchCard() => _call<String>('takeLaunchCard');
  static Future<int?> takeLaunchCategory() => _call<int>('takeLaunchCategory');
  static Future<void> keepScreenOn(bool on) => _call('keepScreenOn', on);
  static Future<void> share(String text) => _call('share', text);
  static Future<void> shareImage(Uint8List png) => _call('shareImage', png);
  static Future<void> openUrl(String url) => _call('openUrl', url);
  static Future<void> openApp(String package, String url) =>
      _call('openApp', {'package': package, 'url': url});

  /// The installed version of one of our apps, or null if it is not there.
  static Future<int?> appVersion(String package) =>
      _call<int>('appVersion', package);

  static Future<Map<dynamic, dynamic>?> account() =>
      _call<Map<dynamic, dynamic>>('account');

  /// Null on success, else `cancelled`, `noAccount` or `failed`.
  static Future<String?> signIn() async {
    try {
      return await channel.invokeMethod<String>('signIn');
    } catch (_) {
      return 'failed';
    }
  }

  static Future<void> signOut() => _call('signOut');

  static Future<String?> filesDir() => _call<String>('filesDir');

  /// A random id shared by our apps on this phone (FamilyId.kt).
  static Future<String> phoneId() async => await _call<String>('phoneId') ?? '';
  static Future<String> device() async => await _call<String>('device') ?? '';

  /// A picture chosen by the person, shrunk, as base64 JPEG. Null if none.
  static Future<String?> pickImage() => _call<String>('pickImage');

  /// The same for a picture the app took of its own screen.
  static Future<String?> shrinkImage(Uint8List png) =>
      _call<String>('shrinkImage', png);

  static Future<String> versionName() async =>
      await _call<String>('versionName') ?? '';

  static Future<bool> requestNotifications() async =>
      await _call<bool>('requestNotifications') ?? false;

  static Future<bool> setReminder({
    required String slot,
    required bool on,
    required int minuteOfDay,
    required String title,
    required String body,
    required int category,
  }) async =>
      await _call<bool>('setReminder', {
        'slot': slot,
        'on': on,
        'minute': minuteOfDay,
        'title': title,
        'body': body,
        'category': category,
      }) ??
      false;

  /// Which location permissions are granted: `fine` and `background`.
  static Future<Map<dynamic, dynamic>?> locationState() =>
      _call<Map<dynamic, dynamic>>('locationState');
  static Future<Map<dynamic, dynamic>?> requestLocation({
    required bool background,
  }) => _call<Map<dynamic, dynamic>>('requestLocation', background);

  static Future<void> allowBattery() => _call('allowBattery');

  static Future<Map<dynamic, dynamic>?> currentLocation() =>
      _call<Map<dynamic, dynamic>>('currentLocation');

  /// Saved places as JSON; they live on the Android side only.
  static Future<String> places() async => await _call<String>('places') ?? '[]';
  static Future<void> setPlaces(String places, {String? inside}) =>
      _call('setPlaces', {'places': places, 'inside': inside});

  /// `home` and `mosque` for the saved places we are in now.
  static Future<List<String>> inside() async => [
    ...?(await _call<List<dynamic>>('inside'))?.cast<String>(),
  ];
  static Future<void> setNudges(String plan) => _call('setNudges', plan);

  static Future<bool> canInstall() async =>
      await _call<bool>('canInstall') ?? true;
  static Future<void> openInstallSettings() => _call('openInstallSettings');
  static Future<bool> install(String path) async =>
      await _call<bool>('install', path) ?? false;

  static Future<int> versionCode() async =>
      await _call<int>('versionCode') ?? 0;

  /// Downloads and verifies a release. Throws PlatformException with code
  /// `space`, `hash` or `network`.
  static Future<String> download(
    String url,
    String sha256,
    int size, {
    String? package,
  }) async => (await channel.invokeMethod<String>('download', {
    'url': url,
    'sha256': sha256,
    'size': size,
    'package': package,
  }))!;
}
