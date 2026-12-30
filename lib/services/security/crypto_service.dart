import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Represents the main encryption key of the user's vault.
///
/// The key is generated randomly and is never derived from a password.
class MasterKey {
  const MasterKey._(this._key);

  final SecretKey _key;
}

/// Identifies the purpose of an encrypted payload.
enum EncryptionPurpose { visitMetadata, attachment }

/// Contains encrypted data and the information required to decrypt it.
class EncryptedPayload {
  EncryptedPayload({
    required this.version,
    required List<int> nonce,
    required List<int> cipherText,
    required List<int> mac,
  }) : nonce = List.unmodifiable(nonce),
       cipherText = List.unmodifiable(cipherText),
       mac = List.unmodifiable(mac);

  final int version;
  final List<int> nonce;
  final List<int> cipherText;
  final List<int> mac;
}

/// Handles all cryptographic operations used by Relit.
class CryptoService {
  static const int encryptionVersion = 1;

  static const int masterKeyLength = 32;
  static const int nonceLength = 12;
  static const int keyLength = 32;

  static const int aadVersion = 1;

  final AesGcm _aesGcm = AesGcm.with256bits(nonceLength: nonceLength);

  final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: keyLength);

  /// Generates a cryptographically secure random master key.
  Future<MasterKey> generateMasterKey() async {
    final key = await _aesGcm.newSecretKey();

    return MasterKey._(key);
  }

  /// Exports the master key bytes for key wrapping.
  ///
  /// The returned bytes must never be logged or persisted in plaintext.
  Future<List<int>> exportMasterKey(MasterKey masterKey) {
    return masterKey._key.extractBytes();
  }

  /// Restores a master key from its original 32 bytes.
  Future<MasterKey> importMasterKey(List<int> bytes) async {
    if (bytes.length != masterKeyLength) {
      throw const FormatException('Invalid master key length.');
    }

    final key = await _aesGcm.newSecretKeyFromBytes(bytes);

    return MasterKey._(key);
  }

  /// Derives a separate encryption key for a specific document and purpose.
  Future<SecretKey> _deriveKey({
    required MasterKey masterKey,
    required String uid,
    required String documentId,
    required EncryptionPurpose purpose,
  }) async {
    final context = utf8.encode(
      jsonEncode(['relit', encryptionVersion, uid, documentId, purpose.name]),
    );

    return _hkdf.deriveKey(secretKey: masterKey._key, info: context);
  }

  /// Builds authenticated additional data.
  ///
  /// These values are authenticated but are not encrypted.
  List<int> _buildAad({
    required String uid,
    required String documentId,
    required EncryptionPurpose purpose,
    required int revision,
  }) {
    return utf8.encode(
      jsonEncode([
        'relit',
        aadVersion,
        uid,
        documentId,
        purpose.name,
        revision,
      ]),
    );
  }

  /// Encrypts bytes using AES-256-GCM.
  Future<EncryptedPayload> encryptBytes({
    required MasterKey masterKey,
    required List<int> clearText,
    required String uid,
    required String documentId,
    required EncryptionPurpose purpose,
    required int revision,
  }) async {
    if (uid.isEmpty || documentId.isEmpty) {
      throw ArgumentError('UID and document ID cannot be empty.');
    }

    if (revision < 0) {
      throw ArgumentError.value(revision, 'revision');
    }

    final encryptionKey = await _deriveKey(
      masterKey: masterKey,
      uid: uid,
      documentId: documentId,
      purpose: purpose,
    );

    final aad = _buildAad(
      uid: uid,
      documentId: documentId,
      purpose: purpose,
      revision: revision,
    );

    final secretBox = await _aesGcm.encrypt(
      clearText,
      secretKey: encryptionKey,
      aad: aad,
    );

    return EncryptedPayload(
      version: encryptionVersion,
      nonce: secretBox.nonce,
      cipherText: secretBox.cipherText,
      mac: secretBox.mac.bytes,
    );
  }

  /// Decrypts bytes and verifies their authenticity.
  ///
  /// Throws an authentication error if the ciphertext, MAC or AAD
  /// has been modified.
  Future<List<int>> decryptBytes({
    required MasterKey masterKey,
    required EncryptedPayload payload,
    required String uid,
    required String documentId,
    required EncryptionPurpose purpose,
    required int revision,
  }) async {
    if (payload.version != encryptionVersion) {
      throw UnsupportedError(
        'Unsupported encryption version: ${payload.version}',
      );
    }

    if (payload.nonce.length != nonceLength || payload.mac.length != 16) {
      throw const FormatException('Invalid AES-GCM parameters.');
    }

    if (uid.isEmpty || documentId.isEmpty) {
      throw ArgumentError('UID and document ID cannot be empty.');
    }

    if (revision < 0) {
      throw ArgumentError.value(revision, 'revision');
    }

    final encryptionKey = await _deriveKey(
      masterKey: masterKey,
      uid: uid,
      documentId: documentId,
      purpose: purpose,
    );

    final aad = _buildAad(
      uid: uid,
      documentId: documentId,
      purpose: purpose,
      revision: revision,
    );

    final secretBox = SecretBox(
      payload.cipherText,
      nonce: payload.nonce,
      mac: Mac(payload.mac),
    );

    return _aesGcm.decrypt(secretBox, secretKey: encryptionKey, aad: aad);
  }
}
