import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // With a background builder in the theme these two clip to their shape by
  // default, which cuts off the glow of the focus.
  test('no outlined or text button clips the focus glow', () {
    final button = RegExp(r'\b(OutlinedButton|TextButton)(\.icon)?\(\s*');
    final clipped = <String>[
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in button.allMatches(file.readAsStringSync()))
            if (!file
                .readAsStringSync()
                .substring(match.end)
                .startsWith('clipBehavior: Clip.none'))
              '${file.path}: ${match[0]!.trim()}',
    ];
    expect(clipped, isEmpty);
  });
}
