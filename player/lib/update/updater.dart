import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// In-app update check against this project's GitHub releases (one anonymous request, no account).
const updateRepo = 'dontaco2000/archive-tv';
const _latestApi = 'https://api.github.com/repos/$updateRepo/releases/latest';

/// Which release file this device installs: 'windows', 'android32', 'android64' or 'linux' (notify only).
String updatePlatform({required bool android64}) => Platform.isWindows
    ? 'windows'
    : Platform.isAndroid
        ? (android64 ? 'android64' : 'android32')
        : 'linux';

const _assetFor = {
  'windows': 'ArchiveTV-Setup.exe',
  'android32': 'ArchiveTV-32bit.apk',
  'android64': 'ArchiveTV-64bit.apk',
};

class UpdateInfo {
  final String version; // '0.9.41'
  final String page; // the release's web page
  final String? url; // direct download (null on Linux: the page is opened instead)
  final int size;
  final String? sha256;
  const UpdateInfo({required this.version, required this.page, this.url, this.size = 0, this.sha256});
  bool get canInstall => url != null;
}

List<int>? _parts(String v) {
  final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)').firstMatch(v.trim());
  return m == null ? null : [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
}

/// True when release tag [latest] ('v0.9.41') is a higher version than [current] ('0.9.40').
bool isNewer(String latest, String current) {
  final a = _parts(latest), b = _parts(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// The update for [platform] described by a GitHub "latest release" JSON, or null (not newer, draft/prerelease,
/// or the platform's file is missing from the release).
UpdateInfo? parseRelease(Map<String, dynamic> j, String current, String platform) {
  if (j['draft'] == true || j['prerelease'] == true) return null;
  final tag = j['tag_name'];
  if (tag is! String || !isNewer(tag, current)) return null;
  final page = j['html_url'] is String ? j['html_url'] as String : 'https://github.com/$updateRepo/releases/latest';
  final version = tag.replaceFirst(RegExp(r'^v'), '');
  final want = _assetFor[platform];
  if (want == null) return UpdateInfo(version: version, page: page);
  for (final a in (j['assets'] is List ? j['assets'] as List : const [])) {
    if (a is Map && a['name'] == want && a['browser_download_url'] is String) {
      final d = a['digest'];
      return UpdateInfo(
        version: version,
        page: page,
        url: a['browser_download_url'] as String,
        size: a['size'] is int ? a['size'] as int : 0,
        sha256: d is String && d.startsWith('sha256:') ? d.substring(7).toLowerCase() : null,
      );
    }
  }
  return null; // release exists but our file is not attached (yet)
}

/// Asks GitHub for the latest release. Null: up to date, offline, rate limited or anything else: never throws.
Future<UpdateInfo?> checkForUpdate(http.Client c, String current, String platform) async {
  try {
    final r = await c
        .get(Uri.parse(_latestApi), headers: {'Accept': 'application/vnd.github+json'})
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(r.body);
    return j is Map<String, dynamic> ? parseRelease(j, current, platform) : null;
  } on Object {
    return null;
  }
}

/// Downloads [u] into [dir] ([onProgress] gets 0..1) and checks its size and SHA-256 when GitHub gave them.
/// Returns the file, or throws a message-bearing [Exception].
Future<File> downloadUpdate(http.Client c, UpdateInfo u, Directory dir, {void Function(double)? onProgress}) async {
  final name = u.url!.split('/').last;
  final f = File('${dir.path}${Platform.pathSeparator}$name');
  dir.createSync(recursive: true);
  if (f.existsSync()) f.deleteSync();
  final r = await c.send(http.Request('GET', Uri.parse(u.url!))).timeout(const Duration(seconds: 30));
  if (r.statusCode != 200) throw Exception('download failed (HTTP ${r.statusCode})');
  final total = u.size > 0 ? u.size : (r.contentLength ?? 0);
  final sink = f.openWrite();
  var got = 0;
  try {
    await for (final chunk in r.stream.timeout(const Duration(seconds: 30))) {
      sink.add(chunk);
      got += chunk.length;
      if (total > 0) onProgress?.call((got / total).clamp(0, 1).toDouble());
    }
  } finally {
    await sink.close();
  }
  if (u.size > 0 && got != u.size) {
    f.deleteSync();
    throw Exception('download incomplete ($got of ${u.size} bytes)');
  }
  if (u.sha256 != null) {
    final h = (await sha256.bind(f.openRead()).first).toString();
    if (h != u.sha256) {
      f.deleteSync();
      throw Exception('download does not match its checksum');
    }
  }
  return f;
}

/// Is a check due? (at most one per 12 hours, unless [force])
bool checkDue(int? lastMs, DateTime now) => lastMs == null || now.millisecondsSinceEpoch - lastMs > 12 * 3600 * 1000;
