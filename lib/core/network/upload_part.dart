import 'package:dio/dio.dart';

/// A file as it is sent to the server, saying what kind of file it is.
///
/// Dio sends a file with no kind as `application/octet-stream`, and the server refuses that
/// wherever it wants a picture, a video or a document ("Profile image must be a JPG, PNG, GIF or
/// WebP image", "must be an image or video"). So every upload is built here, where the kind is
/// read from the file's name. `test/upload_part_test.dart` fails on an upload built elsewhere.
MultipartFile uploadPart(List<int> bytes, String name) =>
    MultipartFile.fromBytes(bytes, filename: name, contentType: fileType(name));

/// The same for a file on the phone.
Future<MultipartFile> uploadPartFromPath(String path) {
  final name = path.split('/').last;
  return MultipartFile.fromFile(path, filename: name, contentType: fileType(name));
}

/// The standard names of the kinds of file a person can pick in the app, by the name's ending.
const _types = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'heif': 'image/heif',
  'bmp': 'image/bmp',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  'm4v': 'video/x-m4v',
  '3gp': 'video/3gpp',
  'pdf': 'application/pdf',
  'doc': 'application/msword',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessorml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
};

/// What kind of file [name] is; null when its ending says nothing, and Dio's own default is sent.
DioMediaType? fileType(String name) {
  final dot = name.lastIndexOf('.');
  final type = dot < 0 ? null : _types[name.substring(dot + 1).toLowerCase()];
  return type == null ? null : DioMediaType.parse(type);
}
