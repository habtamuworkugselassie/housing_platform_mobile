import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/network/upload_part.dart';

/// A file is sent saying what kind of file it is. Sent without, the server refused a profile
/// picture ("must be a JPG, PNG, GIF or WebP image") and every photo of a property or a company.
void main() {
  test('a picked file says its kind, from its name', () {
    expect(uploadPart([1, 2, 3], 'IMG_2041.JPG').contentType.toString(), 'image/jpeg');
    expect(uploadPart([1], 'logo.png').contentType.toString(), 'image/png');
    expect(uploadPart([1], 'walk.through.mp4').contentType.toString(), 'video/mp4');
    expect(uploadPart([1], 'licence.pdf').contentType.toString(), 'application/pdf');
    expect(uploadPart([1], 'IMG_2041.JPG').filename, 'IMG_2041.JPG');
    // A name that says nothing is sent as before.
    expect(fileType('receipt'), isNull);
    expect(uploadPart([1], 'receipt').contentType.toString(), 'application/octet-stream');
  });

  test('no service builds an upload by itself', () {
    final own = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('core/network/upload_part.dart'))
        .where((f) => RegExp(r'MultipartFile\.from').hasMatch(f.readAsStringSync()))
        .map((f) => f.path)
        .toList();
    expect(own, isEmpty, reason: 'use uploadPart / uploadPartFromPath from core/network/upload_part.dart');
  });
}
