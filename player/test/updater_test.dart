import 'package:archive_tv_player/update/updater.dart';
import 'package:archive_tv_player/ui/tv_screen.dart' show UpdateCard;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isNewer compares release tags with the installed version', () {
    expect(isNewer('v0.9.41', '0.9.40'), isTrue);
    expect(isNewer('v0.10.0', '0.9.40'), isTrue);
    expect(isNewer('v1.0.0', '0.9.99'), isTrue);
    expect(isNewer('v0.9.40', '0.9.40'), isFalse);
    expect(isNewer('v0.9.39', '0.9.40'), isFalse);
    expect(isNewer('nightly', '0.9.40'), isFalse);
  });

  Map<String, dynamic> release({String tag = 'v0.9.41', bool pre = false}) => {
        'tag_name': tag,
        'prerelease': pre,
        'html_url': 'https://github.com/x/y/releases/tag/$tag',
        'assets': [
          {'name': 'ArchiveTV-32bit.apk', 'size': 10, 'browser_download_url': 'https://h/32.apk', 'digest': 'sha256:ABCD'},
          {'name': 'ArchiveTV-64bit.apk', 'size': 20, 'browser_download_url': 'https://h/64.apk'},
          {'name': 'ArchiveTV-Setup.exe', 'size': 30, 'browser_download_url': 'https://h/setup.exe'},
        ],
      };

  test('parseRelease picks this platform\'s file', () {
    final a = parseRelease(release(), '0.9.40', 'android32')!;
    expect((a.version, a.url, a.size, a.sha256), ('0.9.41', 'https://h/32.apk', 10, 'abcd'));
    expect(parseRelease(release(), '0.9.40', 'android64')!.url, 'https://h/64.apk');
    expect(parseRelease(release(), '0.9.40', 'windows')!.url, 'https://h/setup.exe');
    final l = parseRelease(release(), '0.9.40', 'linux')!; // notify only
    expect((l.canInstall, l.page), (false, 'https://github.com/x/y/releases/tag/v0.9.41'));
  });

  test('parseRelease ignores same/older versions, prereleases and releases lacking our file', () {
    expect(parseRelease(release(tag: 'v0.9.40'), '0.9.40', 'windows'), isNull);
    expect(parseRelease(release(pre: true), '0.9.40', 'windows'), isNull);
    expect(parseRelease({'tag_name': 'v0.9.41', 'assets': []}, '0.9.40', 'windows'), isNull);
  });

  test('checkDue: at most once per 12 hours', () {
    final now = DateTime(2026, 12, 10, 12);
    expect(checkDue(null, now), isTrue);
    expect(checkDue(now.subtract(const Duration(hours: 11)).millisecondsSinceEpoch, now), isFalse);
    expect(checkDue(now.subtract(const Duration(hours: 13)).millisecondsSinceEpoch, now), isTrue);
  });

  testWidgets('UpdateCard: Update and Ignore buttons call back; status hides them', (t) async {
    final calls = <String>[];
    Widget card(String? status) => MaterialApp(
        home: Scaffold(body: UpdateCard(version: '0.9.41', status: status, canInstall: true, onUpdate: () => calls.add('update'), onIgnore: () => calls.add('ignore'))));
    await t.pumpWidget(card(null));
    expect(find.textContaining('0.9.41'), findsOneWidget);
    await t.tap(find.text('OK: Update'));
    await t.tap(find.text('Back: Ignore'));
    expect(calls, ['update', 'ignore']);
    await t.pumpWidget(card('Downloading 40%'));
    expect(find.text('Downloading 40%'), findsOneWidget);
    expect(find.text('OK: Update'), findsNothing);
  });
}
