import 'package:relit/services/security/crypto_service.dart';

/// Encrypts and decrypts binary file contents.
///
/// This service is platform-independent and does not access the filesystem.
/// File names, MIME types and other metadata must be encrypted separately.
class FileCryptoService {
  FileCryptoService(this._cryptoService);

  final CryptoService _cryptoService;

  /// Encrypts the contents of a file.
  ///
  /// [fileId] must be a stable, unique identifier for this attachment.
  /// The same ID, UID, purpose and revision must be supplied during
  /// decryption.
  ///
  /// The attachment purpose is fixed to prevent accidental use of
  /// visit metadata encryption keys.
  Future<EncryptedPayload> encryptFile({
    required MasterKey masterKey,
    required List<int> fileBytes,
    required String uid,
    required String fileId,
    required int revision,
  }) async {
    _validateContext(uid: uid, fileId: fileId, revision: revision);

    _validateBytes(fileBytes);

    return _cryptoService.encryptBytes(
      masterKey: masterKey,
      clearText: fileBytes,
      uid: uid,
      documentId: fileId,
      purpose: EncryptionPurpose.attachment,
      revision: revision,
    );
  }

  /// Decrypts an encrypted file and returns its original bytes.
  ///
  /// Authentication fails if the payload or any authenticated context
  /// value differs from the original encryption operation.
  Future<List<int>> decryptFile({
    required MasterKey masterKey,
    required EncryptedPayload payload,
    required String uid,
    required String fileId,
    required int revision,
  }) async {
    _validateContext(uid: uid, fileId: fileId, revision: revision);

    return _cryptoService.decryptBytes(
      masterKey: masterKey,
      payload: payload,
      uid: uid,
      documentId: fileId,
      purpose: EncryptionPurpose.attachment,
      revision: revision,
    );
  }

  /// Validates the metadata required for authenticated encryption.
  void _validateContext({
    required String uid,
    required String fileId,
    required int revision,
  }) {
    if (uid.trim().isEmpty) {
      throw const FormatException('User ID cannot be empty.');
    }

    if (fileId.trim().isEmpty) {
      throw const FormatException('File ID cannot be empty.');
    }

    if (revision < 0) {
      throw const FormatException('File revision cannot be negative.');
    }
  }

  /// Ensures every byte is within the valid unsigned byte range.
  void _validateBytes(List<int> bytes) {
    if (bytes.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException('File contents contain an invalid byte.');
    }
  }
}
