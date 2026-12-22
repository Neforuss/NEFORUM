import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every TextField and TextFormField in lib sets contextMenuBuilder', () async {
    final lib = Directory('lib');
    final missing = <String>[];

    await for (final entity in lib.list(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final text = await entity.readAsString();
      var index = 0;
      while (true) {
        final textField = text.indexOf('TextField(', index);
        final textFormField = text.indexOf('TextFormField(', index);
        var start = textField >= 0 ? textField : textFormField;
        if (textFormField >= 0 && (textField < 0 || textFormField < textField)) start = textFormField;
        if (start < 0) break;

        final open = text.indexOf('(', start);
        var depth = 0;
        var end = -1;
        for (var i = open; i < text.length; i++) {
          if (text[i] == '(') depth++;
          if (text[i] == ')') {
            depth--;
            if (depth == 0) {
              end = i;
              break;
            }
          }
        }
        if (end < 0) break;

        final block = text.substring(open, end + 1);
        if (!block.contains('contextMenuBuilder')) {
          final line = text.substring(0, start).split('\n').length;
          missing.add('${entity.path}:$line');
        }
        index = end + 1;
      }
    }

    expect(missing, isEmpty, reason: 'Missing contextMenuBuilder:\n${missing.join('\n')}');
  });
}
