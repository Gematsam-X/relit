import 'package:relit/services/security/crypto_service.dart';
import 'package:relit/services/security/keyring_service.dart';
import 'package:relit/services/security/passkey_prf_service.dart';

/// Defines the operations required from the WebAuthn relying party server.
///
/// The server handles challenges, credential registration and assertion
/// verification. It must never receive the PRF output or the master key.
abstract interface class WebAuthnRelyingParty {
  /// Starts a registration ceremony and returns WebAuthn creation options.
  Future<Map<String, dynamic>> beginRegistration({required String uid});

  /// Verifies and registers the public credential returned by the client.
  ///
  /// The server must validate the challenge, origin, RP ID and credential
  /// ownership. Pending credentials should expire if setup is not completed.
  Future<void> verifyRegistration({
    required String uid,
    required Map<String, dynamic> credential,
  });

  /// Starts authentication for one specific credential.
  ///
  /// The returned options must restrict allowCredentials to [credentialId]
  /// and require user verification.
  Future<Map<String, dynamic>> beginAuthentication({
    required String uid,
    required String credentialId,
  });

  /// Verifies the public authentication assertion.
  ///
  /// The server must validate the challenge, origin, RP ID, signature,
  /// credential ownership and user-verification requirements.
  ///
  /// The assertion must not contain the PRF output.
  Future<void> verifyAuthentication({
    required String uid,
    required String credentialId,
    required Map<String, dynamic> assertion,
  });
}

/// Represents a keyring loaded from persistent storage.
///
/// The revision identifies the persistent document version and is
/// independent of the keyring's cryptographic format version.
class PersistedKeyring {
  PersistedKeyring({required this.keyring, required this.revision}) {
    if (revision < 1) {
      throw ArgumentError.value(
        revision,
        'revision',
        'A persisted keyring revision must be at least 1.',
      );
    }
  }

  final Keyring keyring;
  final int revision;
}

/// Defines the persistence operations required for a keyring.
///
/// Implementations must store only the serialized keyring and must never
/// store plaintext key material.
///
/// Saves must use atomic concurrency control:
/// - A null expected revision means that the keyring must not exist.
/// - A non-null expected revision means that the stored revision must match.
/// - A successful creation starts at revision 1.
/// - Every successful update increments the revision by exactly one.
abstract interface class KeyringRepository {
  /// Loads the keyring belonging to [uid].
  ///
  /// Returns null when no keyring exists.
  Future<PersistedKeyring?> load({required String uid});

  /// Saves a keyring using optimistic concurrency control.
  ///
  /// Returns the new persistent revision.
  ///
  /// Implementations must reject creation or updates when the expected
  /// persistent state does not match the actual stored state.
  Future<int> save({required Keyring keyring, required int? expectedRevision});
}

/// Coordinates passkey operations and the local keyring service.
///
/// This class connects:
/// - WebAuthn ceremonies;
/// - local PRF processing;
/// - master key protection and recovery;
/// - keyring persistence.
///
/// PRF output and the plaintext master key never leave the client.
class PasskeyKeyringCoordinator {
  PasskeyKeyringCoordinator({
    required this._passkeyService,
    required this._keyringService,
    required this._relyingParty,
    required this._repository,
  });

  final PasskeyPrfService _passkeyService;
  final KeyringService _keyringService;
  final WebAuthnRelyingParty _relyingParty;
  final KeyringRepository _repository;

  /// Tracks the persistent revision associated with the active keyring.
  ///
  /// This value is local state and must never be treated as cryptographic
  /// key material or as proof of authorization.
  int? _activeRevision;

  /// Whether a master key is currently available in memory.
  bool get isUnlocked => _keyringService.isUnlocked;

  /// Returns the currently loaded keyring, if available.
  Keyring? get activeKeyring => _keyringService.activeKeyring;

  /// Creates the first keyring for an account.
  ///
  /// The flow is:
  /// 1. Verify that no keyring already exists.
  /// 2. Generate a random PRF salt.
  /// 3. Register a passkey with PRF enabled.
  /// 4. Verify the registration with the relying party server.
  /// 5. Authenticate with that passkey using the same PRF salt.
  /// 6. Generate and protect the master key locally.
  /// 7. Atomically persist the keyring if none exists.
  Future<Keyring> createKeyring({required String uid}) async {
    _validateUid(uid);
    _ensureLocked();

    final existingRecord = await _repository.load(uid: uid);

    if (existingRecord != null) {
      existingRecord.keyring.validate();

      if (existingRecord.keyring.uid != uid) {
        throw const FormatException(
          'The stored keyring belongs to a different user.',
        );
      }

      throw StateError('A keyring already exists for this account.');
    }

    // Generate the salt before starting the registration ceremony.
    final prfSalt = await _keyringService.generatePrfSalt();

    // Register the passkey and verify its public response.
    final registration = await _registerPasskey(uid: uid, prfSalt: prfSalt);

    // A separate authentication ceremony obtains the actual PRF output.
    final authentication = await _authenticateWithCredential(
      uid: uid,
      credentialId: registration.credentialId,
      prfSalt: prfSalt,
    );

    // Generate the master key and protect it using the PRF output.
    final keyring = await _keyringService.createKeyring(
      uid: uid,
      credentialId: registration.credentialId,
      prfSalt: prfSalt,
      prfOutput: authentication.prfOutput,
    );

    // A null expected revision permits creation only if no keyring exists.
    await _persistOrLock(keyring, expectedRevision: null);

    return keyring;
  }

  /// Unlocks an existing keyring using one registered passkey.
  ///
  /// The PRF salt is retrieved from the envelope associated with
  /// [credentialId]. The caller does not need to store or provide it.
  Future<MasterKey> unlockKeyring({
    required String uid,
    required String credentialId,
  }) async {
    _validateUid(uid);

    if (credentialId.trim().isEmpty) {
      throw const FormatException('Credential ID cannot be empty.');
    }

    _ensureLocked();

    final storedRecord = await _repository.load(uid: uid);

    if (storedRecord == null) {
      throw StateError('No keyring exists for this account.');
    }

    final keyring = storedRecord.keyring;
    keyring.validate();

    if (keyring.uid != uid) {
      throw const FormatException(
        'The stored keyring belongs to a different user.',
      );
    }

    final envelope = keyring.envelopeForCredential(credentialId);

    if (envelope == null) {
      throw StateError('No key envelope exists for the selected credential.');
    }

    // Authenticate using the exact salt stored in this credential's envelope.
    final authentication = await _authenticateWithCredential(
      uid: uid,
      credentialId: credentialId,
      prfSalt: envelope.prfSalt,
    );

    // Restore the original master key locally.
    final masterKey = await _keyringService.unlockKeyring(
      keyring: keyring,
      expectedUid: uid,
      credentialId: credentialId,
      prfOutput: authentication.prfOutput,
    );

    // Associate the unlocked keyring with its persistent revision.
    _activeRevision = storedRecord.revision;

    return masterKey;
  }

  /// Adds another passkey protecting the currently active master key.
  ///
  /// The new passkey receives its own PRF salt and encrypted envelope.
  /// The existing master key is not replaced or regenerated.
  ///
  /// The keyring is saved only if its persistent revision has not changed
  /// since it was loaded.
  Future<Keyring> addPasskey({required String uid}) async {
    _validateUid(uid);

    final activeUid = _keyringService.activeUid;

    if (!_keyringService.isUnlocked || activeUid != uid) {
      throw StateError('Unlock this account before adding another passkey.');
    }

    final expectedRevision = _activeRevision;

    if (expectedRevision == null) {
      throw StateError('The persistent keyring revision is unavailable.');
    }

    // Generate an independent PRF salt for the new credential.
    final prfSalt = await _keyringService.generatePrfSalt();

    // Register the additional passkey.
    final registration = await _registerPasskey(uid: uid, prfSalt: prfSalt);

    final authentication = await _authenticateWithCredential(
      uid: uid,
      credentialId: registration.credentialId,
      prfSalt: prfSalt,
    );

    // Protect the existing master key with the new credential.
    final updatedKeyring = await _keyringService.addCredential(
      credentialId: registration.credentialId,
      prfSalt: prfSalt,
      prfOutput: authentication.prfOutput,
    );

    // Reject stale updates instead of overwriting newer keyring versions.
    await _persistOrLock(updatedKeyring, expectedRevision: expectedRevision);

    return updatedKeyring;
  }

  /// Registers a passkey and verifies the registration response.
  Future<PasskeyPrfRegistrationResult> _registerPasskey({
    required String uid,
    required List<int> prfSalt,
  }) async {
    final creationOptions = await _relyingParty.beginRegistration(uid: uid);

    final registration = await _passkeyService.register(
      creationOptions: creationOptions,
      prfSalt: prfSalt,
    );

    await _relyingParty.verifyRegistration(
      uid: uid,
      credential: registration.relyingPartyResponse,
    );

    return registration;
  }

  /// Authenticates with one credential and verifies its public assertion.
  ///
  /// The PRF output is returned locally by PasskeyPrfService. Only the
  /// sanitized WebAuthn assertion is sent to the relying party server.
  Future<PasskeyPrfAuthenticationResult> _authenticateWithCredential({
    required String uid,
    required String credentialId,
    required List<int> prfSalt,
  }) async {
    final requestOptions = await _relyingParty.beginAuthentication(
      uid: uid,
      credentialId: credentialId,
    );

    final authentication = await _passkeyService.authenticate(
      requestOptions: requestOptions,
      prfSalt: prfSalt,
    );

    // Never accept a different credential than the one requested.
    if (authentication.credentialId != credentialId) {
      throw const FormatException(
        'The authenticator returned a different credential.',
      );
    }

    await _relyingParty.verifyAuthentication(
      uid: uid,
      credentialId: credentialId,
      assertion: authentication.relyingPartyResponse,
    );

    return authentication;
  }

  /// Saves a keyring and updates its persistent revision.
  ///
  /// If persistence fails, the local keyring is locked to prevent its
  /// in-memory state from diverging from the persisted state.
  Future<void> _persistOrLock(
    Keyring keyring, {
    required int? expectedRevision,
  }) async {
    try {
      final newRevision = await _repository.save(
        keyring: keyring,
        expectedRevision: expectedRevision,
      );

      final expectedNewRevision = expectedRevision == null
          ? 1
          : expectedRevision + 1;

      if (newRevision != expectedNewRevision) {
        throw StateError(
          'The repository returned an unexpected keyring revision.',
        );
      }

      _activeRevision = newRevision;
    } catch (_) {
      _keyringService.lock();
      _activeRevision = null;
      rethrow;
    }
  }

  /// Locks the keyring and drops the in-memory master key reference.
  ///
  /// Call this before logging out or switching accounts.
  ///
  /// Dart does not guarantee secure zeroization of managed memory.
  void lock() {
    _keyringService.lock();
    _activeRevision = null;
  }

  /// Ensures that no keyring is currently unlocked.
  void _ensureLocked() {
    if (_keyringService.isUnlocked) {
      throw StateError(
        'Lock the current keyring before performing this operation.',
      );
    }

    // A locked keyring must not retain an old persistent revision.
    _activeRevision = null;
  }

  /// Validates the account identifier.
  void _validateUid(String uid) {
    if (uid.trim().isEmpty) {
      throw const FormatException('User ID cannot be empty.');
    }
  }
}
