// Colours that have a name in lib/shared/design/rider_tokens.dart are used by
// that name, never repeated as a hex value, so each is defined only once.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _tokens = 'lib/shared/design/rider_tokens.dart';

Map<String, String> _namedColours() {
  final pattern = RegExp(r'static const (\w+) = Color\(0x([0-9A-Fa-f]{8})\)');
  return {
    for (final match in pattern.allMatches(File(_tokens).readAsStringSync()))
      match.group(2)!.toUpperCase(): match.group(1)!,
  };
}

void main() {
  test('named colours are used by name', () {
    final named = _namedColours();
    expect(named, isNotEmpty);
    final hex = RegExp(r'Color\(0x([0-9A-Fa-f]{8})\)');
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      final path = entity.path.replaceAll(r'\', '/');
      if (entity is! File ||
          !path.endsWith('.dart') ||
          path == _tokens ||
          path.contains('/generated/')) {
        continue;
      }
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final match in hex.allMatches(lines[i])) {
          final name = named[match.group(1)!.toUpperCase()];
          if (name != null) {
            offenders.add('$path:${i + 1} use RiderColors.$name');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
