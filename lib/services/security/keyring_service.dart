import 'dart:convert';
import 'dart:math';

import 'package:relit/services/security/crypto_service.dart';
import 'package:relit/services/security/master_key_protection_service.dart';

/// Represents the persisted keyring metadata for one user.
///
/// The keyring contains encrypted envelopes, never plaintext key material.
class Keyring {
  static const int currentVersion = 1;

  Keyring({
    required this.version,
    required this.uid,
    required this.masterKeyId,
    required List<MasterKeyEnvelope> envelopes,
  }) : envelopes = List.unmodifiable(envelopes) {
    validate();
  }

  final int version;
  final String uid;
  final String masterKeyId;
  final List<MasterKeyEnvelope> envelopes;

  /// Returns the credential IDs registered in this keyring.
  List<String> get credentialIds =>
      List.unmodifiable(envelopes.map((envelope) => envelope.credentialId));

  /// Returns the envelope associated with a credential.
  MasterKeyEnvelope? envelopeForCredential(String credentialId) {
    for (final envelope in envelopes) {
      if (envelope.credentialId == credentialId) {
        return envelope;
      }
    }

    return null;
  }

  /// Validates the keyring format and all its envelopes.
  void validate() {
    if (version != currentVersion) {
      throw UnsupportedError('Unsupported keyring version: $version');
    }

    if (uid.trim().isEmpty || masterKeyId.trim().isEmpty) {
      throw const FormatException('Keyring identity fields cannot be empty.');
    }

    if (envelopes.isEmpty) {
      throw const FormatException(
        'A keyring must contain at least one envelope.',
      );
    }

    final credentialIds = <String>{};

    for (final envelope in envelopes) {
      envelope.validate();

      if (envelope.uid != uid) {
        throw const FormatException('An envelope belongs to a different user.');
      }

      if (envelope.masterKeyId != masterKeyId) {
        throw const FormatException(
          'An envelope belongs to a different master key.',
        );
      }

      if (!credentialIds.add(envelope.credentialId)) {
        throw const FormatException('Duplicate credential ID in keyring.');
      }
    }
  }

  /// Creates a new keyring with an updated envelope list.
  Keyring copyWith({List<MasterKeyEnvelope>? envelopes}) {
    return Keyring(
      version: version,
      uid: uid,
      masterKeyId: masterKeyId,
      envelopes: envelopes ?? this.envelopes,
    );
  }

  /// Converts the keyring to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'uid': uid,
      'masterKeyId': masterKeyId,
      'envelopes': envelopes.map((envelope) => envelope.toJson()).toList(),
    };
  }

  /// Restores a keyring from a JSON-compatible map.
  factory Keyring.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final uid = json['uid'];
    final masterKeyId = json['masterKeyId'];
    final rawEnvelopes = json['envelopes'];

    if (version is! int ||
        uid is! String ||
        masterKeyId is! String ||
        rawEnvelopes is! List) {
      throw const FormatException('Invalid keyring structure.');
    }

    final envelopes = <MasterKeyEnvelope>[];

    for (final value in rawEnvelopes) {
      if (value is! Map) {
        throw const FormatException('Invalid envelope entry in keyring.');
      }

      envelopes.add(
        MasterKeyEnvelope.fromJson(Map<String, dynamic>.from(value)),
      );
    }

    return Keyring(
      version: version,
      uid: uid,
      masterKeyId: masterKeyId,
      envelopes: envelopes,
    );
  }
}

/// Manages the user's master key and its passkey-protected envelopes.
///
/// This service does not communicate with Firebase, Google Drive or WebAuthn.
/// The caller is responsible for obtaining the PRF output from WebAuthn.
class KeyringService {
  KeyringService({
    required this._cryptoService,
    required this._protectionService,
    String Function()? masterKeyIdGenerator,
  }) : _masterKeyIdGenerator = masterKeyIdGenerator ?? _generateMasterKeyId;

  static const int prfOutputLength = 32;
  static const int prfSaltLength = 32;

  final CryptoService _cryptoService;
  final MasterKeyProtectionService _protectionService;
  final String Function() _masterKeyIdGenerator;

  MasterKey? _activeMasterKey;
  Keyring? _activeKeyring;
  String? _activeCredentialId;

  /// Whether a master key is currently available in memory.
  bool get isUnlocked => _activeMasterKey != null;

  /// The currently loaded keyring, if one is unlocked.
  Keyring? get activeKeyring => _activeKeyring;

  /// The ID of the currently loaded master key.
  String? get activeMasterKeyId => _activeKeyring?.masterKeyId;

  /// The UID associated with the currently loaded keyring.
  String? get activeUid => _activeKeyring?.uid;

  /// Returns the active master key.
  ///
  /// Throws if the keyring is locked.
  MasterKey get unlockedMasterKey {
    final masterKey = _activeMasterKey;

    if (masterKey == null) {
      throw StateError('The keyring is locked.');
    }

    return masterKey;
  }

  /// Generates a PRF salt before starting a WebAuthn ceremony.
  ///
  /// The caller must pass this exact salt to WebAuthn and then pass
  /// both the salt and the resulting PRF output to this service.
  Future<List<int>> generatePrfSalt() {
    return _protectionService.generatePrfSalt();
  }

  /// Creates a new keyring and generates its master key.
  ///
  /// [prfSalt] must be the same value used as the WebAuthn PRF input.
  /// [prfOutput] must be the corresponding 32-byte PRF result.
  Future<Keyring> createKeyring({
    required String uid,
    required String credentialId,
    required List<int> prfSalt,
    required List<int> prfOutput,
  }) async {
    _ensureLocked();
    _validateIdentity(uid: uid, credentialId: credentialId);
    _validatePrfMaterial(prfSalt: prfSalt, prfOutput: prfOutput);

    final masterKeyId = _masterKeyIdGenerator();

    if (masterKeyId.trim().isEmpty) {
      throw StateError('The master key ID generator returned an empty value.');
    }

    final masterKey = await _cryptoService.generateMasterKey();

    final envelope = await _protectionService.protectMasterKey(
      masterKey: masterKey,
      prfOutput: prfOutput,
      prfSalt: prfSalt,
      uid: uid,
      credentialId: credentialId,
      masterKeyId: masterKeyId,
    );

    final keyring = Keyring(
      version: Keyring.currentVersion,
      uid: uid,
      masterKeyId: masterKeyId,
      envelopes: [envelope],
    );

    _activeMasterKey = masterKey;
    _activeKeyring = keyring;
    _activeCredentialId = credentialId;

    return keyring;
  }

  /// Unlocks an existing keyring using one of its registered credentials.
  ///
  /// The caller must obtain [prfOutput] by evaluating the PRF with the
  /// salt stored in the matching envelope.
  Future<MasterKey> unlockKeyring({
    required Keyring keyring,
    required String expectedUid,
    required String credentialId,
    required List<int> prfOutput,
  }) async {
    _ensureLocked();
    keyring.validate();

    if (keyring.uid != expectedUid) {
      throw const FormatException('The keyring belongs to a different user.');
    }

    if (prfOutput.length != prfOutputLength ||
        prfOutput.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException('Invalid PRF output.');
    }

    final envelope = keyring.envelopeForCredential(credentialId);

    if (envelope == null) {
      throw StateError('No envelope exists for this credential.');
    }

    final masterKey = await _protectionService.unlockMasterKey(
      envelope: envelope,
      prfOutput: prfOutput,
      expectedUid: expectedUid,
      expectedCredentialId: credentialId,
    );

    _activeMasterKey = masterKey;
    _activeKeyring = keyring;
    _activeCredentialId = credentialId;

    return masterKey;
  }

  /// Adds another passkey envelope for the currently unlocked master key.
  ///
  /// The PRF salt must be generated and evaluated by WebAuthn before
  /// calling this method.
  Future<Keyring> addCredential({
    required String credentialId,
    required List<int> prfSalt,
    required List<int> prfOutput,
  }) async {
    final masterKey = unlockedMasterKey;
    final keyring = _requireActiveKeyring();

    if (credentialId.trim().isEmpty) {
      throw ArgumentError.value(
        credentialId,
        'credentialId',
        'Credential ID cannot be empty.',
      );
    }

    if (keyring.envelopeForCredential(credentialId) != null) {
      throw StateError('This credential is already registered.');
    }

    _validatePrfMaterial(prfSalt: prfSalt, prfOutput: prfOutput);

    final envelope = await _protectionService.protectMasterKey(
      masterKey: masterKey,
      prfOutput: prfOutput,
      prfSalt: prfSalt,
      uid: keyring.uid,
      credentialId: credentialId,
      masterKeyId: keyring.masterKeyId,
    );

    final updatedKeyring = keyring.copyWith(
      envelopes: [...keyring.envelopes, envelope],
    );

    _activeKeyring = updatedKeyring;

    return updatedKeyring;
  }

  /// Removes a credential envelope from the active keyring.
  ///
  /// At least one credential must remain registered.
  /// The caller must require fresh user verification before removal.
  Keyring removeCredential(String credentialId) {
    final keyring = _requireActiveKeyring();

    final envelopeExists = keyring.envelopeForCredential(credentialId) != null;

    if (!envelopeExists) {
      throw StateError('The credential is not registered.');
    }

    if (keyring.envelopes.length <= 1) {
      throw StateError('The last registered credential cannot be removed.');
    }

    final updatedKeyring = keyring.copyWith(
      envelopes: keyring.envelopes
          .where((envelope) => envelope.credentialId != credentialId)
          .toList(),
    );

    _activeKeyring = updatedKeyring;

    if (_activeCredentialId == credentialId) {
      _activeCredentialId = null;
    }

    return updatedKeyring;
  }

  /// Locks the keyring by dropping references to its in-memory state.
  ///
  /// Dart does not guarantee secure zeroization of managed memory.
  void lock() {
    _activeMasterKey = null;
    _activeKeyring = null;
    _activeCredentialId = null;
  }

  Keyring _requireActiveKeyring() {
    final keyring = _activeKeyring;

    if (_activeMasterKey == null || keyring == null) {
      throw StateError('The keyring is locked.');
    }

    return keyring;
  }

  void _ensureLocked() {
    if (isUnlocked) {
      throw StateError('Lock the current keyring before loading another one.');
    }
  }

  void _validateIdentity({required String uid, required String credentialId}) {
    if (uid.trim().isEmpty || credentialId.trim().isEmpty) {
      throw const FormatException('UID and credential ID cannot be empty.');
    }
  }

  void _validatePrfMaterial({
    required List<int> prfSalt,
    required List<int> prfOutput,
  }) {
    if (prfSalt.length != prfSaltLength ||
        prfOutput.length != prfOutputLength ||
        prfSalt.any((byte) => byte < 0 || byte > 255) ||
        prfOutput.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException('Invalid PRF material.');
    }
  }

  static String _generateMasterKeyId() {
    final random = Random.secure();

    final bytes = List<int>.generate(16, (_) => random.nextInt(256));

    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}
