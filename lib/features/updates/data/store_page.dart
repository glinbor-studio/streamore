import 'dart:io';

/// Store ID of Streamore in Microsoft Store.
const storeProductId = '9NHR5R59ZSVC';

/// Opens Streamore's page in the Microsoft Store app, where a pending
/// update can be installed.
///
/// Explorer hands the store link to the Store app. It reports a non-zero
/// exit code even when it works, so only a failure to start it counts.
Future<void> openStorePage() async {
  await Process.start('explorer.exe', const [
    'ms-windows-store://pdp/?productid=$storeProductId',
  ], mode: .detached);
}
