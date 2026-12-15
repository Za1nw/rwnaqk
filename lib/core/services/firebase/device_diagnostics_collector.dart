import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Snapshot of non-PII device and application metadata for App Check diagnostics.
@immutable
class DeviceDiagnosticsInfo {
  const DeviceDiagnosticsInfo({
    required this.appVersion,
    required this.buildNumber,
    required this.platform,
    required this.osVersion,
    required this.deviceManufacturer,
    required this.deviceModel,
    required this.environment,
  });

  final String appVersion;
  final String buildNumber;
  final String platform;
  final String osVersion;
  final String deviceManufacturer;
  final String deviceModel;
  final String environment;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'app_version': appVersion,
    'build_number': buildNumber,
    'platform': platform,
    'os_version': osVersion,
    'device_manufacturer': deviceManufacturer,
    'device_model': deviceModel,
    'environment': environment,
  };
}

/// Collects privacy-safe device and app metadata without any PII or hardware IDs.
class DeviceDiagnosticsCollector {
  DeviceDiagnosticsCollector({
    DeviceInfoPlugin? deviceInfo,
    Future<PackageInfo> Function()? packageInfoLoader,
  }) : _deviceInfo = deviceInfo, // ignore: prefer_initializing_formals
       _packageInfoLoader = packageInfoLoader; // ignore: prefer_initializing_formals

  final DeviceInfoPlugin? _deviceInfo;
  final Future<PackageInfo> Function()? _packageInfoLoader;

  DeviceDiagnosticsInfo? _cached;

  static String currentEnvironment() {
    if (kReleaseMode) return 'release';
    if (kProfileMode) return 'profile';
    return 'debug';
  }

  /// Collects and caches device/app metadata; falls back safely in tests or unsupported platforms.
  Future<DeviceDiagnosticsInfo> collect() async {
    if (_cached != null) return _cached!;

    String appVersion = 'unknown';
    String buildNumber = '0';
    try {
      final pkg =
          await (_packageInfoLoader?.call() ?? PackageInfo.fromPlatform());
      if (pkg.version.trim().isNotEmpty) appVersion = pkg.version.trim();
      if (pkg.buildNumber.trim().isNotEmpty) {
        buildNumber = pkg.buildNumber.trim();
      }
    } catch (_) {}

    String platform = _safePlatformName();
    String osVersion = _safeOsVersion();
    String manufacturer = 'unknown';
    String model = 'unknown';

    try {
      final plugin = _deviceInfo ?? DeviceInfoPlugin();
      if (!kIsWeb && Platform.isAndroid) {
        final android = await plugin.androidInfo;
        platform = 'android';
        osVersion = android.version.release.trim().isNotEmpty
            ? '${android.version.release.trim()} (SDK ${android.version.sdkInt})'
            : 'SDK ${android.version.sdkInt}';
        manufacturer = _truncate(android.manufacturer.trim(), 64);
        model = _truncate(android.model.trim(), 64);
      } else if (!kIsWeb && Platform.isIOS) {
        final ios = await plugin.iosInfo;
        platform = 'ios';
        osVersion = ios.systemVersion.trim().isNotEmpty
            ? ios.systemVersion.trim()
            : osVersion;
        manufacturer = 'Apple';
        model = _truncate(ios.utsname.machine.trim(), 64);
      }
    } catch (_) {}

    final info = DeviceDiagnosticsInfo(
      appVersion: appVersion,
      buildNumber: buildNumber,
      platform: platform,
      osVersion: osVersion,
      deviceManufacturer: manufacturer.isEmpty ? 'unknown' : manufacturer,
      deviceModel: model.isEmpty ? 'unknown' : model,
      environment: currentEnvironment(),
    );

    _cached = info;
    return info;
  }

  static String _safePlatformName() {
    if (kIsWeb) return 'web';
    try {
      return Platform.operatingSystem;
    } catch (_) {
      return 'unknown';
    }
  }

  static String _safeOsVersion() {
    if (kIsWeb) return 'web';
    try {
      return _truncate(Platform.operatingSystemVersion, 64);
    } catch (_) {
      return 'unknown';
    }
  }

  static String _truncate(String value, int maxLen) {
    if (value.length <= maxLen) return value;
    return value.substring(0, maxLen);
  }
}
