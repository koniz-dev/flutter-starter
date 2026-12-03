set -euo pipefail
export PATH="/Users/nguyenanhkiet/Playground/flutter-starter/.git/codex-issue-work/sdk-3501/flutter/bin:$PATH"
cd /tmp/flutter-starter-1439-rename
sed -i.bak "s/^name: flutter_starter$/name: my_app/" pubspec.yaml
rm pubspec.yaml.bak
NEW=my_app
git grep -lz 'package:flutter_starter/' -- lib test integration_test tool \
  examples bricks/feature_clean scripts/dev/create_feature.sh \
  scripts/dev/create_feature.ps1 'docs/*.dart' CONTRIBUTING.md \
  | xargs -0 perl -pi -e "s#package:flutter_starter/#package:${NEW}/#g"
flutter pub get
dart fix --apply --code=directives_ordering
export NAME='My App'                    # display name
export PACKAGE=my_app                   # the package name from section 1
export ANDROID_ID=com.mycompany.my_app  # Android namespace and applicationId
export APPLE_ID=com.mycompany.myApp     # iOS and macOS bundle identifier
export ORG="${ANDROID_ID%.*}"

# The display name and the template ids, everywhere outside docs/.
git grep -lz -e 'Flutter Starter' -e 'com\.example\.flutter' -- . \
  ':!docs' ':!bricks' ':!LICENSE' ':!.github/workflows/scripts-smoke.yml' \
  | xargs -0 perl -pi -e '
      s/com\.example\.flutterStarter/$ENV{APPLE_ID}/g;
      s/com\.example\.flutter_starter/$ENV{ANDROID_ID}/g;
      s/Flutter Starter/$ENV{NAME}/g'

# The launcher label and Patrol's app name are the display name; in the
# desktop and web runners the bare template name is the binary, window
# and page name. A bare `com.example` (the company and copyright lines)
# becomes ORG; one that starts an id set above, such as an APPLE_ID of
# com.example.myApp, is left alone.
perl -pi -e 's/android:label="flutter_starter"/android:label="$ENV{NAME}"/' \
  android/app/src/main/AndroidManifest.xml
perl -pi -e 's/^(  app_name:) flutter_starter$/$1 $ENV{NAME}/' pubspec.yaml
perl -pi -e 's/flutter_starter/$ENV{PACKAGE}/g; s/com\.example(?!\w|\.\w)/$ENV{ORG}/g' \
  ios/Runner/Info.plist web/index.html web/manifest.json \
  linux/CMakeLists.txt linux/runner/my_application.cc \
  windows/CMakeLists.txt windows/runner/Runner.rc windows/runner/main.cpp \
  macos/Runner/Configs/AppInfo.xcconfig macos/Runner.xcodeproj/project.pbxproj \
  macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme

# MainActivity and the Patrol test runner live in a directory named after
# the Android id, and must stay in the same package.
for src in main/kotlin androidTest/java; do
  mkdir -p "android/app/src/$src/${ANDROID_ID//.//}"
  git mv android/app/src/$src/com/example/flutter_starter/* \
    "android/app/src/$src/${ANDROID_ID//.//}/"
done

flutter gen-l10n
flutter test --reporter expanded test/tooling/setup_brick_bundle_id_test.dart test/tooling/strip_arb_keys_test.dart
