import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/updates/data/store_page.dart';

void main() {
  test('the Store page opens through the shell, not Explorer', () {
    // Explorer opened a Documents folder instead of the store link.
    final (executable, arguments) = storePageCommand;
    expect(executable, 'rundll32.exe');
    expect(arguments, [
      'url.dll,FileProtocolHandler',
      'ms-windows-store://pdp/?productid=9NHR5R59ZSVC',
    ]);
  });
}
