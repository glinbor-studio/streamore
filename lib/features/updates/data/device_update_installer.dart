import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:streamora/features/updates/domain/update_installer.dart';
import 'package:streamora/features/updates/domain/update_release.dart';

/// [UpdateInstaller] for the real device.
///
/// Android phones download the APK into the cache and open the
/// system installer through the activity's method channel, which
/// also reports whether this is a television and which ABI the
/// device runs. Windows downloads the setup and launches it. The
/// user always confirms in the system installer; nothing installs
/// silently.
class DeviceUpdateInstaller implements UpdateInstaller {
  /// Creates the installer. [client] and [channel] are for tests.
  new({http.Client? client, MethodChannel? channel})
    : _client = client ?? http.Client(),
      _channel =
          channel ??
          const MethodChannel('dev.streamora.streamora/update_installer');

  final http.Client _client;
  final MethodChannel _channel;

  @override
  Future<UpdateTarget> target() async {
    if (Platform.isWindows) return UpdateTarget.windows;
    if (!Platform.isAndroid) return UpdateTarget.unsupported;
    try {
      final info = await _channel.invokeMapMethod<String, Object?>(
        'deviceInfo',
      );
      if (info?['isTelevision'] == true) return UpdateTarget.television;
      return switch (info?['primaryAbi']) {
        'arm64-v8a' => UpdateTarget.androidArm64,
        'armeabi-v7a' || 'armeabi' => UpdateTarget.androidLegacy,
        _ => UpdateTarget.unsupported,
      };
    } on PlatformException {
      return UpdateTarget.unsupported;
    } on MissingPluginException {
      return UpdateTarget.unsupported;
    }
  }

  @override
  Future<InstallOutcome> downloadAndOpen(
    ReleaseAsset asset, {
    required void Function(double? progress) onProgress,
  }) async {
    if (!Platform.isAndroid && !Platform.isWindows) {
      return InstallOutcome.unsupported;
    }
    final file = await _download(asset, onProgress: onProgress);
    if (Platform.isWindows) {
      await Process.start(file.path, const [], mode: .detached);
      return InstallOutcome.opened;
    }
    final result = await _channel.invokeMethod<String>('installApk', {
      'path': file.path,
    });
    return switch (result) {
      'opened' => InstallOutcome.opened,
      'needsInstallPermission' => InstallOutcome.needsInstallPermission,
      _ => InstallOutcome.unsupported,
    };
  }

  /// Streams the asset into the cache as `<name>.part` and renames
  /// it when complete, so a half-written file is never installed.
  Future<File> _download(
    ReleaseAsset asset, {
    required void Function(double? progress) onProgress,
  }) async {
    final cache = await getTemporaryDirectory();
    final directory = Directory('${cache.path}/streamore-update');
    await directory.create(recursive: true);
    final target = File('${directory.path}/${asset.name}');
    final partial = File('${target.path}.part');
    final response = await _client.send(
      http.Request('GET', Uri.parse(asset.downloadUrl)),
    );
    if (response.statusCode != 200) {
      throw HttpException('The download answered ${response.statusCode}');
    }
    final total = response.contentLength;
    final sink = partial.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress(total == null || total == 0 ? null : received / total);
      }
      await sink.flush();
      await sink.close();
    } on Object {
      await sink.close();
      if (partial.existsSync()) await partial.delete();
      rethrow;
    }
    if (target.existsSync()) await target.delete();
    return await partial.rename(target.path);
  }
}
