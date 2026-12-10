import "dart:typed_data";

import "package:firebase_storage/firebase_storage.dart";

/// Uploads a player portrait to the project's Firebase Storage bucket.
///
/// The account photo in the app bar is a separate Google profile image and
/// is not stored here.
class PlayerPhotoStore {
  const PlayerPhotoStore({FirebaseStorage? storage}) : _storage = storage;

  final FirebaseStorage? _storage;

  FirebaseStorage get _bucket => _storage ?? FirebaseStorage.instance;

  Future<String> upload({
    required String clubId,
    required String seasonId,
    required String playerId,
    required Uint8List bytes,
  }) async {
    final ref = _bucket.ref(
      "clubs/$clubId/seasons/$seasonId/players/$playerId/avatar.jpg",
    );
    await ref.putData(
      bytes,
      SettableMetadata(contentType: "image/jpeg"),
    );
    return ref.getDownloadURL();
  }
}
