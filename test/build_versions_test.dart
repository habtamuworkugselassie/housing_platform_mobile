import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/update/app_update.dart';

/// Every Android build has a version code and a version name of its own (the owner, 2026-12-23).
/// Google Play refuses a code it has seen, and a phone with the website's APK is told about a
/// newer one only when the number rose. This reads `codemagic.yaml`, so a new workflow that
/// builds with the bare pubspec number fails here.
void main() {
  final yaml = File('codemagic.yaml').readAsStringSync();

  /// The script lines around each `flutter build apk|appbundle`, back to the step's start.
  List<String> androidBuildSteps() {
    final lines = yaml.split('\n');
    final steps = <String>[];
    for (var i = 0; i < lines.length; i++) {
      if (!RegExp(r'flutter build (apk|appbundle)\b').hasMatch(lines[i])) continue;
      var start = i;
      while (start > 0 && !lines[start].contains('- name:')) {
        start--;
      }
      var end = i;
      while (end + 1 < lines.length && lines[end].trimRight().endsWith(r'\')) {
        end++;
      }
      steps.add(lines.sublist(start, end + 1).join('\n'));
    }
    return steps;
  }

  test('every Android build takes a new version code and a name that carries it', () {
    final steps = androidBuildSteps();
    // The Play bundle shared by the three tracks, the two APK workflows, and the AAB that the
    // automatic website build (android-apk-publish) also builds so one push ships both the website
    // APK and the Play internal release from one commit (the owner, 2026-12-27).
    expect(steps, hasLength(4));
    for (final step in steps) {
      expect(step, contains(r'BUILD_NUMBER=$((BASE_NUMBER + PROJECT_BUILD_NUMBER))'), reason: step);
      expect(step, contains(r'BUILD_NAME="$BUILD_NAME.$BUILD_NUMBER"'), reason: step);
      expect(step, contains(r'--build-number="$BUILD_NUMBER"'), reason: step);
      expect(step, contains(r'--build-name="$BUILD_NAME"'), reason: step);
      expect(step, contains(r'--dart-define=APP_BUILD="$BUILD_NUMBER"'), reason: step);
      // The counter must be there, or the build stops: never a silent fall back to the pubspec number.
      expect(step, contains('PROJECT_BUILD_NUMBER is not set'), reason: step);
    }
  });

  test('the three Play tracks all build with that one step', () {
    for (final workflow in ['android-internal', 'android-alpha', 'android-production']) {
      final at = yaml.indexOf('\n  $workflow:');
      expect(at, greaterThan(0), reason: workflow);
      final next = RegExp(r'\n  [a-z0-9-]+:\n').firstMatch(yaml.substring(at + 1));
      final body = yaml.substring(at, next == null ? yaml.length : at + 1 + next.start);
      expect(body, contains('VERSION_TAG'), reason: workflow);
      expect(body, isNot(contains('flutter build')), reason: '$workflow must not build on its own');
    }
  });

  /// The text of one workflow, from its name to the next one.
  String workflow(String name) {
    final at = yaml.indexOf('\n  $name:');
    expect(at, greaterThan(0), reason: name);
    final next = RegExp(r'\n  [a-z0-9-]+:\n').firstMatch(yaml.substring(at + 1));
    return yaml.substring(at, next == null ? yaml.length : at + 1 + next.start);
  }

  test('the app\'s debugging is never built into production', () {
    // The owner, 2026-12-23: debugging is for testing builds only.
    expect(workflow('android-production'), contains('APP_DEBUG: "false"'));
    expect(workflow('ios-testflight'), isNot(contains('APP_DEBUG')));
    for (final testing in ['android-internal', 'android-alpha', 'android-apk']) {
      expect(workflow(testing), contains('APP_DEBUG: "true"'), reason: testing);
    }
    // Every Android build says which it is, and the Play step refuses a production build with it.
    for (final step in androidBuildSteps()) {
      expect(step, contains(r'--dart-define=APP_DEBUG="$APP_DEBUG"'), reason: step);
      expect(step, contains('APP_DEBUG must be true or false'), reason: step);
    }
    expect(yaml, contains('A production build cannot have APP_DEBUG'));
  });

  test('the app knows its own build number however large it grows', () {
    expect(AppUpdateChecker.installedBuild(2057, built: 57), 57);
    // Past 1000 the version code alone would be read wrong (3204 -> 204).
    expect(AppUpdateChecker.installedBuild(3204, built: 1204), 1204);
    expect(AppUpdateChecker.installedBuild(2009, built: 0), 9);
  });
}
