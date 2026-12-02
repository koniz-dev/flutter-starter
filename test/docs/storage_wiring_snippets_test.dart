import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'doc_snippets.dart';

void main() {
  test('the complete storage replacement recipe analyzes', () {
    final blocks = importingDartBlocks(
      File('docs/api/core/storage.md').readAsStringSync(),
    );
    expect(blocks, isNotEmpty);
    final problems = analyzeSnippets('storage_wiring', blocks);
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
