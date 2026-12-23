import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/widgets/sized_image.dart';

/// A picture from the server is read at the size it is shown, never whole. A company page with 38
/// properties read 81 photos of 3500 x 2300 pixels whole (32 MB each) and the phone closed the app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('core/widgets/sized_image.dart'))
      .toList();

  test('no screen reads a network picture at its full size', () {
    final whole = <String>[];
    for (final file in sources) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (RegExp(r'Image\.network\(').hasMatch(line) || RegExp(r'(?<![A-Za-z])NetworkImage\(').hasMatch(line)) {
          whole.add('${file.path}:${i + 1}');
        }
      }
    }
    expect(whole, isEmpty, reason: 'use netImage / sizedNetworkImage from core/widgets/sized_image.dart');
  });

  test('a cached picture names the size it is kept at', () {
    final unsized = <String>[];
    for (final file in sources) {
      final text = file.readAsStringSync();
      for (final match in RegExp(r'CachedNetworkImage(Provider)?\(').allMatches(text)) {
        // The call's own arguments: up to the matching bracket.
        var depth = 0;
        var end = match.end - 1;
        for (; end < text.length; end++) {
          if (text[end] == '(') depth++;
          if (text[end] == ')' && --depth == 0) break;
        }
        final call = text.substring(match.start, end);
        if (!call.contains('memCacheWidth') && !call.contains('maxWidth:')) {
          unsized.add('${file.path}: ${call.split('\n').first}');
        }
      }
    }
    expect(unsized, isEmpty, reason: 'give memCacheWidth: decodeWidth(width)');
  });

  testWidgets('a picture is read at the width of its box, and never wider than a sharp screen needs', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // The whole screen: 360 logical pixels at 3 pixels each.
    expect(decodeWidth(), 1080);
    // A 96-pixel thumbnail is read 360 pixels wide (288, up to the next step), not 3500.
    expect(decodeWidth(96), 360);
    // A box wider than the screen is still the screen.
    expect(decodeWidth(5000), 1080);
    expect(decodeWidth(double.infinity), 1080);

    tester.view.physicalSize = const Size(2880, 5120);
    tester.view.devicePixelRatio = 4;
    expect(decodeWidth(), maxDecodeWidth);

    final image = netImage('https://example.test/a.jpg', width: 96);
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, 480);
    expect((image.image as ResizeImage).policy, ResizeImagePolicy.fit);
    // The one picture opened to look at closely is read at the widest size.
    expect((sizedNetworkImage('https://example.test/a.jpg', zoomable: true) as ResizeImage).width, maxDecodeWidth);
  });
}
