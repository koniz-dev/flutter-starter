// SessionGeneration.invalidate() runs its listeners from a copy of the list.
// Iterated directly, a listener that removes itself (or adds another) would
// raise a ConcurrentModificationError from the loop itself - outside the
// per-listener try/catch - so the forced-logout path that calls invalidate()
// unguarded would stop before clearing the stored tokens.

import 'package:flutter_starter/core/session/session_generation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a listener that removes itself during invalidate() neither throws '
      'nor skips the next listener', () {
    final generation = SessionGeneration();
    final calls = <String>[];
    late void Function() selfRemoving;
    selfRemoving = () {
      calls.add('first');
      generation.removeListener(selfRemoving);
    };
    generation
      ..addListener(selfRemoving)
      ..addListener(() => calls.add('second'));

    expect(generation.invalidate, returnsNormally);
    expect(calls, ['first', 'second']);

    calls.clear();
    generation.invalidate();
    expect(calls, ['second'], reason: 'the removal took effect');
  });

  test('a listener that adds another during invalidate() does not throw; '
      'the new one runs from the next invalidate()', () {
    final generation = SessionGeneration();
    final calls = <String>[];
    var added = false;
    generation.addListener(() {
      calls.add('adder');
      if (!added) {
        added = true;
        generation.addListener(() => calls.add('added'));
      }
    });

    expect(generation.invalidate, returnsNormally);
    expect(calls, ['adder']);

    calls.clear();
    generation.invalidate();
    expect(calls, ['adder', 'added']);
  });
}
