import 'dart:io' show Platform;

// SDK-004: DeviceInfo helper
//
// Produces the `device` block for events per LLD §6.10.
class DeviceInfo {
  final String os;
  final String osVersion;
  final String model;

  const DeviceInfo({
    required this.os,
    required this.osVersion,
    required this.model,
  });

  Map<String, dynamic> toJson() => {
        "os": os,
        "osVersion": osVersion,
        "model": model,
      };

  /// Collects best-effort device information without external packages.
  /// In tests / unsupported platforms returns `unknown`.
  static DeviceInfo collect() {
    try {
      String os = "unknown";
      String osVersion = "unknown";
      String model = "unknown";

      if (Platform.isAndroid) {
        os = "android";
        osVersion = Platform.operatingSystemVersion;
        model = "android-device";
      } else if (Platform.isIOS) {
        os = "ios";
        osVersion = Platform.operatingSystemVersion;
        model = "ios-device";
      } else if (Platform.isMacOS) {
        os = "macos";
        osVersion = Platform.operatingSystemVersion;
        model = "macos-device";
      } else if (Platform.isWindows) {
        os = "windows";
        osVersion = Platform.operatingSystemVersion;
        model = "windows-device";
      } else if (Platform.isLinux) {
        os = "linux";
        osVersion = Platform.operatingSystemVersion;
        model = "linux-device";
      }

      return DeviceInfo(os: os, osVersion: osVersion, model: model);
    } catch (_) {
      // Never let SDK crash the host app (LLD §15.1).
      return const DeviceInfo(
        os: "unknown",
        osVersion: "unknown",
        model: "unknown",
      );
    }
  }
}
