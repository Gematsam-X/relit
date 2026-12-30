import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:relit/services/security/crypto_service.dart';

/// Contains the encrypted master key and the public parameters
/// required to recover it with the corresponding passkey.
class MasterKeyEnvelope {
  MasterKeyEnvelope({
    required this.version,
    required this.uid,
    required this.credentialId,
    required this.masterKeyId,
    required List<int> prfSalt,
    required List<int> hkdfSalt,
    required List<int> nonce,
    required List<int> cipherText,
    required List<int> mac,
  }) : prfSalt = List.unmodifiable(prfSalt),
       hkdfSalt = List.unmodifiable(hkdfSalt),
       nonce = List.unmodifiable(nonce),
       cipherText = List.unmodifiable(cipherText),
       mac = List.unmodifiable(mac);

  final int version;
  final String uid;
  final String credentialId;
  final String masterKeyId;

  final List<int> prfSalt;
  final List<int> hkdfSalt;
  final List<int> nonce;
  final List<int> cipherText;
  final List<int> mac;

  /// Converts the envelope into a JSON-compatible representation.
  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'uid': uid,
      'credentialId': credentialId,
      'masterKeyId': masterKeyId,
      'prfSalt': base64UrlEncode(prfSalt),
      'hkdfSalt': base64UrlEncode(hkdfSalt),
      'nonce': base64UrlEncode(nonce),
      'cipherText': base64UrlEncode(cipherText),
      'mac': base64UrlEncode(mac),
    };
  }

  /// Restores an envelope from its JSON representation.
  factory MasterKeyEnvelope.fromJson(Map<String, dynamic> json) {
    List<int> decode(String field) {
      final value = json[field];

      if (value is! String) {
        throw FormatException('Invalid envelope field: $field');
      }

      return base64Url.decode(base64Url.normalize(value));
    }

    final envelope = MasterKeyEnvelope(
      version: json['version'] as int,
      uid: json['uid'] as String,
      credentialId: json['credentialId'] as String,
      masterKeyId: json['masterKeyId'] as String,
      prfSalt: decode('prfSalt'),
      hkdfSalt: decode('hkdfSalt'),
      nonce: decode('nonce'),
      cipherText: decode('cipherText'),
      mac: decode('mac'),
    );

    envelope.validate();

    return envelope;
  }

  /// Validates the structure before attempting decryption.
  void validate() {
    if (version != MasterKeyProtectionService.envelopeVersion) {
      throw UnsupportedError('Unsupported envelope version.');
    }

    if (uid.isEmpty || credentialId.isEmpty || masterKeyId.isEmpty) {
      throw const FormatException('Invalid envelope identity.');
    }

    if (prfSalt.length != 32 || hkdfSalt.length != 32) {
      throw const FormatException('Invalid KDF salt length.');
    }

    if (nonce.length != 12 || mac.length != 16) {
      throw const FormatException('Invalid AES-GCM parameters.');
    }

    if (cipherText.length != 32) {
      throw const FormatException('Invalid encrypted master key length.');
    }
  }
}

/// Protects and restores the master key using a passkey PRF result.
class MasterKeyProtectionService {
  MasterKeyProtectionService(this._cryptoService);

  static const int envelopeVersion = 2;

  static const int keyLength = 32;
  static const int saltLength = 32;
  static const int nonceLength = 12;
  static const int macLength = 16;

  final CryptoService _cryptoService;

  final AesGcm _cipher = AesGcm.with256bits();

  final Hkdf _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: keyLength);

  /// Generates a random 32-byte salt for the WebAuthn PRF extension.
  ///
  /// This value is public and must be reused for the same credential.
  Future<List<int>> generatePrfSalt() async {
    final randomKey = await _cipher.newSecretKey();

    return randomKey.extractBytes();
  }

  /// Decodes the base64url PRF result returned by the passkey plugin.
  ///
  /// The PRF result must never be sent to the backend or stored.
  static List<int> decodePrfOutput(String encodedResult) {
    final bytes = base64Url.decode(base64Url.normalize(encodedResult));

    if (bytes.length != keyLength) {
      throw const FormatException('Invalid PRF output length.');
    }

    return bytes;
  }

  /// Derives the key used to encrypt the master key.
  Future<SecretKey> _deriveWrappingKey({
    required List<int> prfOutput,
    required List<int> prfSalt,
    required List<int> hkdfSalt,
    required String uid,
    required String credentialId,
    required String masterKeyId,
  }) async {
    // Encode each context field independently to avoid ambiguous concatenation.
    final info = utf8.encode(
      jsonEncode([
        'relit',
        'master-key-wrap',
        envelopeVersion,
        uid,
        credentialId,
        masterKeyId,
        base64Url.encode(prfSalt),
      ]),
    );

    return _hkdf.deriveKey(
      secretKey: SecretKey(prfOutput),
      nonce: hkdfSalt,
      info: info,
    );
  }

  /// Builds authenticated metadata for the encrypted master key.
  List<int> _buildAad({
    required int version,
    required String uid,
    required String credentialId,
    required String masterKeyId,
    required List<int> prfSalt,
    required List<int> hkdfSalt,
  }) {
    return utf8.encode(
      jsonEncode([
        'relit-master-key-envelope',
        version,
        uid,
        credentialId,
        masterKeyId,
        base64Url.encode(prfSalt),
        base64Url.encode(hkdfSalt),
      ]),
    );
  }

  /// Encrypts the master key using a passkey-derived wrapping key.
  Future<MasterKeyEnvelope> protectMasterKey({
    required MasterKey masterKey,
    required List<int> prfOutput,
    required List<int> prfSalt,
    required String uid,
    required String credentialId,
    required String masterKeyId,
  }) async {
    if (prfOutput.length != keyLength) {
      throw const FormatException('Invalid PRF output length.');
    }

    if (prfSalt.length != saltLength) {
      throw const FormatException('Invalid PRF salt length.');
    }

    if (uid.isEmpty || credentialId.isEmpty || masterKeyId.isEmpty) {
      throw ArgumentError('Envelope identity cannot be empty.');
    }

    // Generate an independent random salt for HKDF.
    final randomKey = await _cipher.newSecretKey();
    final hkdfSalt = await randomKey.extractBytes();

    final wrappingKey = await _deriveWrappingKey(
      prfOutput: prfOutput,
      prfSalt: prfSalt,
      hkdfSalt: hkdfSalt,
      uid: uid,
      credentialId: credentialId,
      masterKeyId: masterKeyId,
    );

    final aad = _buildAad(
      version: envelopeVersion,
      uid: uid,
      credentialId: credentialId,
      masterKeyId: masterKeyId,
      prfSalt: prfSalt,
      hkdfSalt: hkdfSalt,
    );

    final masterKeyBytes = await _cryptoService.exportMasterKey(masterKey);

    final encrypted = await _cipher.encrypt(
      masterKeyBytes,
      secretKey: wrappingKey,
      aad: aad,
    );

    return MasterKeyEnvelope(
      version: envelopeVersion,
      uid: uid,
      credentialId: credentialId,
      masterKeyId: masterKeyId,
      prfSalt: prfSalt,
      hkdfSalt: hkdfSalt,
      nonce: encrypted.nonce,
      cipherText: encrypted.cipherText,
      mac: encrypted.mac.bytes,
    );
  }

  /// Restores the master key after successful PRF authentication.
  Future<MasterKey> unlockMasterKey({
    required MasterKeyEnvelope envelope,
    required List<int> prfOutput,
    required String expectedUid,
    required String expectedCredentialId,
  }) async {
    envelope.validate();

    if (prfOutput.length != keyLength) {
      throw const FormatException('Invalid PRF output length.');
    }

    if (envelope.uid != expectedUid ||
        envelope.credentialId != expectedCredentialId) {
      throw const FormatException('Envelope identity mismatch.');
    }

    final wrappingKey = await _deriveWrappingKey(
      prfOutput: prfOutput,
      prfSalt: envelope.prfSalt,
      hkdfSalt: envelope.hkdfSalt,
      uid: envelope.uid,
      credentialId: envelope.credentialId,
      masterKeyId: envelope.masterKeyId,
    );

    final aad = _buildAad(
      version: envelope.version,
      uid: envelope.uid,
      credentialId: envelope.credentialId,
      masterKeyId: envelope.masterKeyId,
      prfSalt: envelope.prfSalt,
      hkdfSalt: envelope.hkdfSalt,
    );

    final secretBox = SecretBox(
      envelope.cipherText,
      nonce: envelope.nonce,
      mac: Mac(envelope.mac),
    );

    final masterKeyBytes = await _cipher.decrypt(
      secretBox,
      secretKey: wrappingKey,
      aad: aad,
    );

    return _cryptoService.importMasterKey(masterKeyBytes);
  }
}
