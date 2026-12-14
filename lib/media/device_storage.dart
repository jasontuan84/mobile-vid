/// The phone's shared folders, for the file browser: access to them, their
/// paths, the folder last browsed, and where browser outputs are saved.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_info.dart';

/// Whether the app may read the photos, videos and sounds in shared folders.
enum MediaAccess {
  granted,
  denied,

  /// Refused for good: only the app's system settings can grant it.
  blocked,
}

class DeviceStorage {
  const DeviceStorage();

  static const _channel = MethodChannel('mobilevid/storage');
  static const _folderKey = 'browser.folder';

  static MediaAccess _access(String? s) => MediaAccess.values.firstWhere(
    (a) => a.name == s,
    orElse: () => MediaAccess.denied,
  );

  Future<MediaAccess> mediaAccess() async =>
      _access(await _channel.invokeMethod<String>('mediaAccess'));

  Future<MediaAccess> requestMediaAccess() async =>
      _access(await _channel.invokeMethod<String>('requestMediaAccess'));

  Future<void> openAppSettings() => _channel.invokeMethod('openAppSettings');

  /// The top of shared storage, e.g. /storage/emulated/0.
  Future<String> storageRoot() async =>
      (await _channel.invokeMethod<String>('storageRoot'))!;

  /// The shared Download folder.
  Future<String> downloads() async => (await _channel.invokeMethod<String>(
    'publicDirectory',
    {'type': 'downloads'},
  ))!;

  /// Music/MobileVID, where sounds made in the browser are saved, created
  /// if needed.
  Future<Directory> audioOutput() async {
    final music = await _channel.invokeMethod<String>('publicDirectory', {
      'type': 'music',
    });
    final dir = Directory('$music/${AppInfo.appName}');
    await dir.create(recursive: true);
    return dir;
  }

  /// Tells the media index about a new file, so music apps list it.
  Future<void> scanFile(String path) =>
      _channel.invokeMethod('scanFile', {'path': path});

  /// Whether deleting other apps' files shows a system dialog first, as
  /// from Android 11. Then the app need not ask too.
  Future<bool> systemConfirmsDelete() async =>
      Platform.isAndroid &&
      (await _channel.invokeMethod<int>('sdkInt') ?? 0) >= 30;

  /// Deletes the files at [paths] for good. On Android 11 and later the
  /// system first asks the person, once for them all; this returns when
  /// that is answered. Check which files are gone to know what happened.
  Future<void> deleteFiles(List<String> paths) =>
      _channel.invokeMethod('deleteFiles', {'paths': paths});

  /// The folder to open the browser in: the last one browsed if it is
  /// still there, else Download.
  Future<String> startFolder() async {
    final last = await SharedPreferencesAsync().getString(_folderKey);
    if (last != null && await Directory(last).exists()) return last;
    return downloads();
  }

  Future<void> rememberFolder(String path) =>
      SharedPreferencesAsync().setString(_folderKey, path);
}
