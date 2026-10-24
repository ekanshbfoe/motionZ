/// A content-addressed media blob: projects reference media by SHA-256 so blobs
/// can be deduplicated locally and uploaded later (ADR-0008, ADR-0010).
class MediaRef {
  const MediaRef({
    required this.sha256,
    required this.mimeType,
    required this.byteLength,
  });
  final String sha256;
  final String mimeType;
  final int byteLength;
}

abstract interface class MediaStore {
  /// Imports a file into the store and returns its content address.
  Future<MediaRef> import(String sourcePath, {required String mimeType});

  /// Local path for a stored blob, or null if it is missing on this device.
  Future<String?> localPath(String sha256);

  Future<bool> contains(String sha256);
}
