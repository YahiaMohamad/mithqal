import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mithqal/screens/publisher_screen.dart';
import 'package:mithqal/services/family.dart';
import 'package:mithqal/services/platform.dart';
import 'package:mithqal/services/store.dart';
import 'package:mithqal/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _hash = 'a' * 64;

String _versions(String url, [String? hash]) =>
    '{"com.mashhood.app":{"versionCode":20,"url":"$url","sha256":"${hash ?? _hash}","size":5}}';

const _url =
    'https://github.com/YahiaMohamad/mashhood/releases/download/x/a.apk';

const _catalog =
    '{"publisher":{"name":"يحيى","about":"تطبيقات"},"apps":[{"id":"com.mashhood.app",'
    '"name":"مشهود","apk":"https://github.com/YahiaMohamad/mashhood/releases"}]}';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.load();
  });

  test('the button follows what is installed', () {
    final latest = FamilyRelease.parse(_versions(_url))['com.mashhood.app'];
    expect(cardAction(null, latest), CardAction.download);
    expect(cardAction(null, null), CardAction.download);
    expect(cardAction(19, latest), CardAction.update);
    expect(cardAction(20, latest), CardAction.open);
    expect(cardAction(3, null), CardAction.open);
  });

  test('only our own repositories and a whole hash are accepted', () {
    expect(
      FamilyRelease.parse(_versions('https://evil.example/a.apk')),
      isEmpty,
    );
    expect(FamilyRelease.parse(_versions(_url, 'abc')), isEmpty);
    expect(FamilyRelease.parse('not json'), isEmpty);
    expect(FamilyRelease.parse(_versions(_url)), hasLength(1));
  });

  for (final refusal in ['hash', 'package', null]) {
    testWidgets('download from the card: ${refusal ?? 'installs'}', (
      tester,
    ) async {
      final installed = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Native.channel,
        (call) async {
          switch (call.method) {
            case 'appVersion':
              return 19;
            case 'download':
              expect((call.arguments as Map)['package'], 'com.mashhood.app');
              if (refusal != null) throw PlatformException(code: refusal);
              return '/tmp/a.apk';
            case 'install':
              installed.add(call.arguments);
              return true;
          }
          return null;
        },
      );
      Store.instance.catalog = _catalog;
      Store.instance.versions = _versions(_url);
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const PublisherScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('افتح'), findsOneWidget);
      await tester.ensureVisible(find.text('حدّث'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حدّث'));
      await tester.pumpAndSettle();
      expect(installed, refusal == null ? ['/tmp/a.apk'] : isEmpty);
      expect(
        find.text('التنزيل ماكملش. جرّب تاني'),
        refusal == null ? findsNothing : findsOneWidget,
      );
      expect(find.text('حدّث'), findsOneWidget);
    });
  }
}
