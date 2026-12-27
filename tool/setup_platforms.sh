#!/usr/bin/env bash
# Genera le cartelle android/ e ios/ (non versionate) e applica le modifiche.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter create --project-name d_repo_lab --org dev.drepolab --platforms=android,ios . >/dev/null
rm -f test/widget_test.dart
MANIFEST=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="[^"]*"/android:label="D. Repo Lab"/' "$MANIFEST"
grep -q 'android.permission.INTERNET' "$MANIFEST" || \
  sed -i 's#<manifest xmlns:android="http://schemas.android.com/apk/res/android">#&\n    <uses-permission android:name="android.permission.INTERNET"/>#' "$MANIFEST"
grep -q 'android.permission.INTERNET' "$MANIFEST"
flutter pub get
dart run flutter_launcher_icons
