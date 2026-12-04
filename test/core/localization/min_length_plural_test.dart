// The min-length validation messages took a plain int, so Arabic read
// "على الأقل 2 أحرف" where the dual "حرفين" is needed, and English would say
// "at least 1 characters" for a minimum of 1. They are ICU plurals now.

import 'package:flutter/widgets.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar'));

  test('English agrees with a minimum of 1 and of 8', () {
    expect(en.passwordMinLength(1), 'Password must be at least 1 character');
    expect(en.passwordMinLength(8), 'Password must be at least 8 characters');
    expect(en.nameMinLength(1), 'Name must be at least 1 character');
  });

  test('Arabic uses the dual for 2 and the right form for 3-10 and 11-99', () {
    expect(ar.nameMinLength(2), contains('حرفين'));
    expect(ar.passwordMinLength(2), contains('حرفين'));
    expect(ar.passwordMinLength(8), contains('8 أحرف'));
    expect(ar.passwordMinLength(11), contains('11 حرفًا'));
    expect(ar.nameMinLength(1), contains('حرف واحد'));
  });
}
