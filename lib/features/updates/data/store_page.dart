import 'dart:io';

/// Store ID of Streamore in Microsoft Store.
const storeProductId = '9NHR5R59ZSVC';

/// Program and arguments that open Streamore's page in the Store app.
///
/// `url.dll` hands the link to the shell, which opens it with the app
/// registered for `ms-windows-store:`. Explorer, given the same link,
/// opened a Documents folder.
const (String, List<String>) storePageCommand = (
  'rundll32.exe',
  [
    'url.dll,FileProtocolHandler',
    'ms-windows-store://pdp/?productid=$storeProductId',
  ],
);

/// Opens Streamore's page in the Microsoft Store app, where a pending
/// update can be installed. Only a failure to start the command counts
/// as an error.
Future<void> openStorePage() async {
  final (executable, arguments) = storePageCommand;
  await Process.start(executable, arguments, mode: .detached);
}
