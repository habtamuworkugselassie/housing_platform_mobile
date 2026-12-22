import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Google Play rejects an app that asks to read all photos, videos or files without a core need.
/// A plugin (open_filex) adds those permissions; the app's manifest must take them out again.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  test('the broad storage and media permissions are removed from the build', () {
    for (final name in [
      'READ_EXTERNAL_STORAGE',
      'READ_MEDIA_IMAGES',
      'READ_MEDIA_VIDEO',
      'READ_MEDIA_AUDIO',
    ]) {
      expect(
        manifest,
        contains('android:name="android.permission.$name" tools:node="remove"'),
        reason: '$name must be removed',
      );
    }
  });

  test('the advertising ID is not used, as declared in the Play Console', () {
    expect(
      manifest,
      contains('android:name="com.google.android.gms.permission.AD_ID" tools:node="remove"'),
    );
  });

  test('no permission that Play restricts is asked for', () {
    for (final name in [
      'MANAGE_EXTERNAL_STORAGE',
      'REQUEST_INSTALL_PACKAGES',
      'QUERY_ALL_PACKAGES',
      'ACCESS_BACKGROUND_LOCATION',
      'READ_SMS',
      'READ_CALL_LOG',
    ]) {
      expect(manifest, isNot(contains('android.permission.$name"')), reason: name);
    }
  });
}
