import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../settings/settings_store.dart';
import '../ui/about_overlay.dart' show appVersion;
import 'updater.dart';

/// Checks GitHub for a newer release and installs it (Windows: silent installer, Android: system installer,
/// Linux: opens the release page). The screen shows [info] / [status] on a card and in the menu.
class UpdateService extends ChangeNotifier {
  final Settings settings;
  final void Function() save;
  final void Function(String) log;
  final Future<void> Function() exitApp; // Windows: the clean close the installer waits for
  final void Function(String) openPage;
  final http.Client _http = http.Client();
  static const _device = MethodChannel('archivetv/device');

  UpdateService({required this.settings, required this.save, required this.log, required this.exitApp, required this.openPage});

  UpdateInfo? info; // a newer release, whether or not the user ignored it
  String? status; // "Checking...", "Downloading 40%", an error...
  bool busy = false;

  /// Newer release the user has not said Ignore to (the banner and the menu's highlight use this).
  UpdateInfo? get offer => info != null && info!.version != settings.updateIgnored ? info : null;

  Future<String> _platform() async {
    var is64 = false;
    if (Platform.isAndroid) {
      try {
        is64 = await _device.invokeMethod<bool>('is64') ?? false;
      } on Object {
        is64 = false;
      }
    }
    return updatePlatform(android64: is64);
  }

  /// At launch (once per 12 h) or from the menu ([force]). Quiet: errors only reach the log.
  Future<void> check({bool force = false}) async {
    if (busy || (!force && (!settings.updateCheck || !checkDue(settings.updateCheckedAt, DateTime.now())))) return;
    busy = true;
    status = force ? 'Checking for updates...' : null;
    notifyListeners();
    final u = await checkForUpdate(_http, appVersion, await _platform());
    settings.updateCheckedAt = DateTime.now().millisecondsSinceEpoch;
    save();
    info = u;
    if (u != null && force) settings.updateIgnored = null; // asked for it by hand: show it
    status = force && u == null ? 'Archive TV is up to date ($appVersion)' : null;
    busy = false;
    log(u == null ? 'update check: none' : 'update check: ${u.version} available');
    notifyListeners();
  }

  void ignore() {
    if (info == null) return;
    settings.updateIgnored = info!.version;
    save();
    notifyListeners();
  }

  /// Downloads and starts the installer. Windows closes the app for it; Android hands over to the system installer.
  Future<void> install() async {
    final u = info;
    if (u == null || busy) return;
    if (!u.canInstall) {
      openPage(u.page);
      return;
    }
    busy = true;
    status = 'Downloading...';
    notifyListeners();
    try {
      if (Platform.isAndroid && !(await _device.invokeMethod<bool>('canInstall') ?? false)) {
        status = 'Allow Archive TV to install apps, then choose Update again';
        await _device.invokeMethod('installSettings');
        return;
      }
      final dir = Platform.isAndroid ? await getTemporaryDirectory() : Directory('${Directory.systemTemp.path}${Platform.pathSeparator}ArchiveTVUpdate');
      final f = await downloadUpdate(_http, u, dir, onProgress: (p) {
        status = 'Downloading ${(p * 100).round()}%';
        notifyListeners();
      });
      status = 'Installing ${u.version}...';
      notifyListeners();
      log('update: installing ${f.path}');
      if (Platform.isAndroid) {
        await _device.invokeMethod('installApk', f.path);
      } else {
        await Process.start(f.path, ['/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/RELAUNCH=1'], mode: ProcessStartMode.detached);
        await exitApp(); // the installer replaces our files, then starts the new version
      }
    } on Object catch (e) {
      status = 'Update failed: ${e.toString().replaceFirst('Exception: ', '')}';
      log('update failed: $e');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _http.close();
    super.dispose();
  }
}
