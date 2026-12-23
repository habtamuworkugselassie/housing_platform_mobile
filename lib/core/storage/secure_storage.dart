import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The phone's locked storage (the sign-in, the visitor badge, a saved reservation). One
/// definition for every user of it.
///
/// It can stop opening: when the app is installed again, Android may bring back what it held,
/// locked with a key that is gone. `resetOnError` empties it then, and [readSecure] never throws,
/// so the person is signed out instead of every request waiting behind a spinner for ever.
const appSecureStorage = FlutterSecureStorage(aOptions: AndroidOptions(resetOnError: true));

/// What is stored under [key]; null when there is nothing or the storage cannot be read (it is
/// emptied then, so the next read is clean).
Future<String?> readSecure(FlutterSecureStorage storage, String key) async {
  try {
    return await storage.read(key: key);
  } catch (_) {
    await clearSecure(storage);
    return null;
  }
}

/// Empties the storage; a storage that cannot be emptied is left as it is.
Future<void> clearSecure(FlutterSecureStorage storage) async {
  try {
    await storage.deleteAll();
  } catch (_) {}
}
