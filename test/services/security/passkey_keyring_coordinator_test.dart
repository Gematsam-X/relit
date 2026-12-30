import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:passkeys/types.dart';

import 'package:relit/services/security/crypto_service.dart';
import 'package:relit/services/security/keyring_service.dart';
import 'package:relit/services/security/master_key_protection_service.dart';
import 'package:relit/services/security/passkey_keyring_coordinator.dart';
import 'package:relit/services/security/passkey_prf_service.dart';

const String testUid = 'test-user-123';
const String firstCredentialId = 'credential-1';
const String secondCredentialId = 'credential-2';

final List<int> testPrfOutput = List<int>.generate(32, (index) => index);

void main() {
  late CryptoService cryptoService;
  late MasterKeyProtectionService protectionService;
  late KeyringService keyringService;

  late FakePasskeyAuthenticator authenticator;
  late FakeWebAuthnRelyingParty relyingParty;
  late FakeKeyringRepository repository;

  late PasskeyPrfService passkeyService;
  late PasskeyKeyringCoordinator coordinator;

  setUp(() {
    cryptoService = CryptoService();

    protectionService = MasterKeyProtectionService(cryptoService);

    keyringService = KeyringService(
      cryptoService: cryptoService,
      protectionService: protectionService,
      masterKeyIdGenerator: () => 'test-master-key',
    );

    authenticator = FakePasskeyAuthenticator();

    relyingParty = FakeWebAuthnRelyingParty();

    repository = FakeKeyringRepository();

    passkeyService = PasskeyPrfService(authenticator: authenticator);

    coordinator = PasskeyKeyringCoordinator(
      passkeyService: passkeyService,
      keyringService: keyringService,
      relyingParty: relyingParty,
      repository: repository,
    );

    authenticator.queuedCredentialIds = [firstCredentialId, secondCredentialId];
  });

  group('Keyring creation', () {
    test('Creates and persists a keyring successfully', () async {
      final keyring = await coordinator.createKeyring(uid: testUid);

      expect(keyring.uid, testUid);
      expect(keyring.version, Keyring.currentVersion);
      expect(keyring.masterKeyId, 'test-master-key');

      expect(keyring.envelopes, hasLength(1));
      expect(keyring.envelopes.single.credentialId, firstCredentialId);

      expect(repository.savedKeyrings, hasLength(1));
      expect(repository.keyrings[testUid], same(keyring));

      expect(coordinator.isUnlocked, isTrue);
      expect(keyringService.activeUid, testUid);

      expect(authenticator.registrationRequests, hasLength(1));
      expect(authenticator.authenticationRequests, hasLength(1));

      expect(relyingParty.events, [
        'beginRegistration',
        'verifyRegistration',
        'beginAuthentication',
        'verifyAuthentication',
      ]);
    });

    test(
      'Uses the same PRF salt for registration and authentication',
      () async {
        await coordinator.createKeyring(uid: testUid);

        final registrationRequest = authenticator.registrationRequests.single;

        final authenticationRequest =
            authenticator.authenticationRequests.single;

        expect(registrationRequest.prf, isNotNull);
        expect(authenticationRequest.prf, isNotNull);

        expect(authenticationRequest.prf, registrationRequest.prf);
      },
    );

    test('Does not send the PRF output to the relying party server', () async {
      await coordinator.createKeyring(uid: testUid);

      final assertion = relyingParty.lastAuthenticationAssertion;

      expect(assertion, isNotNull);

      final serializedAssertion = jsonEncode(assertion);

      final encodedPrfOutput = base64Url
          .encode(testPrfOutput)
          .replaceAll('=', '');

      expect(serializedAssertion, isNot(contains(encodedPrfOutput)));

      expect(assertion!['clientExtensionResults'], isEmpty);
    });

    test('Rejects creation when a keyring already exists', () async {
      final existingKeyring = await _createStoredKeyring(
        cryptoService: cryptoService,
        protectionService: protectionService,
        uid: testUid,
        credentialId: firstCredentialId,
      );

      repository.keyrings[testUid] = existingKeyring;

      await expectLater(
        coordinator.createKeyring(uid: testUid),
        throwsA(isA<StateError>()),
      );

      expect(authenticator.registrationRequests, isEmpty);
      expect(authenticator.authenticationRequests, isEmpty);

      expect(repository.savedKeyrings, isEmpty);
      expect(coordinator.isUnlocked, isFalse);
    });

    test('Rejects creation when the passkey does not support PRF', () async {
      authenticator.prfEnabled = false;

      await expectLater(
        coordinator.createKeyring(uid: testUid),
        throwsA(isA<PasskeyPrfUnavailableException>()),
      );

      expect(authenticator.registrationRequests, hasLength(1));
      expect(authenticator.authenticationRequests, isEmpty);

      expect(relyingParty.events, ['beginRegistration']);

      expect(repository.savedKeyrings, isEmpty);
      expect(coordinator.isUnlocked, isFalse);
    });

    test(
      'Does not unlock when server authentication verification fails',
      () async {
        relyingParty.authenticationVerificationError = StateError(
          'Authentication verification failed.',
        );

        await expectLater(
          coordinator.createKeyring(uid: testUid),
          throwsA(isA<StateError>()),
        );

        expect(repository.savedKeyrings, isEmpty);
        expect(repository.keyrings, isEmpty);
        expect(coordinator.isUnlocked, isFalse);
      },
    );

    test('Locks the keyring when persistence fails', () async {
      repository.saveError = StateError('Persistence failed.');

      await expectLater(
        coordinator.createKeyring(uid: testUid),
        throwsA(isA<StateError>()),
      );

      expect(coordinator.isUnlocked, isFalse);
      expect(keyringService.activeKeyring, isNull);
      expect(repository.savedKeyrings, isEmpty);
    });

    test('Rejects an empty user ID', () async {
      await expectLater(
        coordinator.createKeyring(uid: '  '),
        throwsA(isA<FormatException>()),
      );

      expect(authenticator.registrationRequests, isEmpty);
      expect(repository.savedKeyrings, isEmpty);
    });

    test('Rejects creation when another keyring is already unlocked', () async {
      await coordinator.createKeyring(uid: testUid);

      await expectLater(
        coordinator.createKeyring(uid: 'another-user'),
        throwsA(isA<StateError>()),
      );

      expect(authenticator.registrationRequests, hasLength(1));
      expect(repository.savedKeyrings, hasLength(1));
    });
  });

  group('Keyring unlocking', () {
    test('Unlocks an existing keyring successfully', () async {
      final createdKeyring = await coordinator.createKeyring(uid: testUid);

      coordinator.lock();

      expect(coordinator.isUnlocked, isFalse);

      final restoredMasterKey = await coordinator.unlockKeyring(
        uid: testUid,
        credentialId: firstCredentialId,
      );

      expect(coordinator.isUnlocked, isTrue);
      expect(keyringService.activeUid, testUid);

      expect(restoredMasterKey, same(keyringService.unlockedMasterKey));

      expect(keyringService.activeKeyring, same(createdKeyring));

      expect(relyingParty.authenticationRequests.last, firstCredentialId);
    });

    test('Uses the PRF salt stored in the matching envelope', () async {
      final keyring = await coordinator.createKeyring(uid: testUid);

      final envelope = keyring.envelopes.single;

      coordinator.lock();

      authenticator.authenticationRequests.clear();

      await coordinator.unlockKeyring(
        uid: testUid,
        credentialId: firstCredentialId,
      );

      final authenticationRequest = authenticator.authenticationRequests.single;

      final expectedSalt = base64Url
          .encode(envelope.prfSalt)
          .replaceAll('=', '');

      expect(authenticationRequest.prf, expectedSalt);
    });

    test('Rejects unlocking when no keyring exists', () async {
      await expectLater(
        coordinator.unlockKeyring(
          uid: testUid,
          credentialId: firstCredentialId,
        ),
        throwsA(isA<StateError>()),
      );

      expect(authenticator.authenticationRequests, isEmpty);
      expect(coordinator.isUnlocked, isFalse);
    });

    test('Rejects unlocking with an unregistered credential', () async {
      final keyring = await _createStoredKeyring(
        cryptoService: cryptoService,
        protectionService: protectionService,
        uid: testUid,
        credentialId: firstCredentialId,
      );

      repository.keyrings[testUid] = keyring;

      await expectLater(
        coordinator.unlockKeyring(
          uid: testUid,
          credentialId: 'unknown-credential',
        ),
        throwsA(isA<StateError>()),
      );

      expect(authenticator.authenticationRequests, isEmpty);
      expect(coordinator.isUnlocked, isFalse);
    });

    test('Rejects a keyring belonging to another user', () async {
      final foreignKeyring = await _createStoredKeyring(
        cryptoService: cryptoService,
        protectionService: protectionService,
        uid: 'another-user',
        credentialId: firstCredentialId,
      );

      repository.keyrings[testUid] = foreignKeyring;

      await expectLater(
        coordinator.unlockKeyring(
          uid: testUid,
          credentialId: firstCredentialId,
        ),
        throwsA(isA<FormatException>()),
      );

      expect(authenticator.authenticationRequests, isEmpty);
      expect(coordinator.isUnlocked, isFalse);
    });

    test('Rejects an authenticator returning a different credential', () async {
      await coordinator.createKeyring(uid: testUid);

      coordinator.lock();

      authenticator.authenticationCredentialIdOverride = 'different-credential';

      await expectLater(
        coordinator.unlockKeyring(
          uid: testUid,
          credentialId: firstCredentialId,
        ),
        throwsA(isA<FormatException>()),
      );

      expect(coordinator.isUnlocked, isFalse);

      // The assertion must not be sent to the relying party.
      expect(
        relyingParty.events.where((event) => event == 'verifyAuthentication'),
        hasLength(1),
      );
    });

    test('Does not unlock when server verification fails', () async {
      await coordinator.createKeyring(uid: testUid);

      coordinator.lock();

      relyingParty.authenticationVerificationError = StateError(
        'Invalid assertion.',
      );

      await expectLater(
        coordinator.unlockKeyring(
          uid: testUid,
          credentialId: firstCredentialId,
        ),
        throwsA(isA<StateError>()),
      );

      expect(coordinator.isUnlocked, isFalse);
    });
  });

  group('Adding another passkey', () {
    test('Adds a second credential without replacing the master key', () async {
      final originalKeyring = await coordinator.createKeyring(uid: testUid);

      final originalEnvelope = originalKeyring.envelopes.single;
      final originalMasterKeyId = originalKeyring.masterKeyId;

      final updatedKeyring = await coordinator.addPasskey(uid: testUid);

      expect(updatedKeyring.envelopes, hasLength(2));

      expect(updatedKeyring.masterKeyId, originalMasterKeyId);

      expect(updatedKeyring.envelopes.first, same(originalEnvelope));

      expect(updatedKeyring.credentialIds, [
        firstCredentialId,
        secondCredentialId,
      ]);

      expect(coordinator.isUnlocked, isTrue);

      expect(repository.savedKeyrings, hasLength(2));

      expect(repository.keyrings[testUid], same(updatedKeyring));

      expect(authenticator.registrationRequests, hasLength(2));
      expect(authenticator.authenticationRequests, hasLength(2));

      final secondEnvelope = updatedKeyring.envelopes.last;

      final secondRegistrationPrf = authenticator.registrationRequests.last.prf;

      final secondAuthenticationPrf =
          authenticator.authenticationRequests.last.prf;

      final expectedSecondSalt = base64Url
          .encode(secondEnvelope.prfSalt)
          .replaceAll('=', '');

      expect(secondRegistrationPrf, expectedSecondSalt);
      expect(secondAuthenticationPrf, expectedSecondSalt);
    });

    test('Rejects adding a passkey when the keyring is locked', () async {
      await expectLater(
        coordinator.addPasskey(uid: testUid),
        throwsA(isA<StateError>()),
      );

      expect(authenticator.registrationRequests, isEmpty);
      expect(authenticator.authenticationRequests, isEmpty);
      expect(repository.savedKeyrings, isEmpty);
    });

    test('Rejects adding a passkey for a different account', () async {
      await coordinator.createKeyring(uid: testUid);

      await expectLater(
        coordinator.addPasskey(uid: 'another-user'),
        throwsA(isA<StateError>()),
      );

      expect(authenticator.registrationRequests, hasLength(1));
      expect(repository.savedKeyrings, hasLength(1));
    });

    test('Locks the keyring if saving the updated keyring fails', () async {
      await coordinator.createKeyring(uid: testUid);

      repository.saveError = StateError('Updated keyring could not be saved.');

      await expectLater(
        coordinator.addPasskey(uid: testUid),
        throwsA(isA<StateError>()),
      );

      expect(coordinator.isUnlocked, isFalse);
      expect(keyringService.activeKeyring, isNull);
    });
  });

  group('Locking', () {
    test('Clears the active keyring and master key references', () async {
      await coordinator.createKeyring(uid: testUid);

      expect(coordinator.isUnlocked, isTrue);
      expect(coordinator.activeKeyring, isNotNull);

      coordinator.lock();

      expect(coordinator.isUnlocked, isFalse);
      expect(coordinator.activeKeyring, isNull);
      expect(keyringService.activeUid, isNull);
      expect(keyringService.activeMasterKeyId, isNull);
    });
  });
}

/// Creates a valid stored keyring without unlocking the tested service.
Future<Keyring> _createStoredKeyring({
  required CryptoService cryptoService,
  required MasterKeyProtectionService protectionService,
  required String uid,
  required String credentialId,
}) async {
  final masterKey = await cryptoService.generateMasterKey();

  final prfSalt = await protectionService.generatePrfSalt();

  final envelope = await protectionService.protectMasterKey(
    masterKey: masterKey,
    prfOutput: testPrfOutput,
    prfSalt: prfSalt,
    uid: uid,
    credentialId: credentialId,
    masterKeyId: 'test-master-key',
  );

  return Keyring(
    version: Keyring.currentVersion,
    uid: uid,
    masterKeyId: 'test-master-key',
    envelopes: [envelope],
  );
}

/// Fake implementation of the WebAuthn authenticator.
class FakePasskeyAuthenticator implements PasskeyAuthenticatorInterface {
  final List<RegisterRequestType> registrationRequests = [];
  final List<AuthenticateRequestType> authenticationRequests = [];

  List<String> queuedCredentialIds = [];

  bool prfEnabled = true;

  String? _lastRegisteredCredentialId;
  String? authenticationCredentialIdOverride;

  List<int> prfOutput = List<int>.from(testPrfOutput);

  @override
  Future<RegisterResponseType> register(RegisterRequestType request) async {
    registrationRequests.add(request);

    final credentialId = queuedCredentialIds.isNotEmpty
        ? queuedCredentialIds.removeAt(0)
        : 'credential-${registrationRequests.length}';

    _lastRegisteredCredentialId = credentialId;

    return RegisterResponseType(
      id: credentialId,
      rawId: credentialId,
      clientDataJSON: 'test-client-data',
      attestationObject: 'test-attestation-object',
      transports: const ['internal'],
      clientExtensionResults: <String?, Object?>{
        'prf': <String, Object?>{'enabled': prfEnabled},
      },
    );
  }

  @override
  Future<AuthenticateResponseType> authenticate(
    AuthenticateRequestType request,
  ) async {
    authenticationRequests.add(request);

    final credentialId =
        authenticationCredentialIdOverride ??
        _lastRegisteredCredentialId ??
        'credential-1';

    final encodedPrfOutput = base64Url.encode(prfOutput).replaceAll('=', '');

    return AuthenticateResponseType(
      id: credentialId,
      rawId: credentialId,
      clientDataJSON: 'test-client-data',
      authenticatorData: 'test-authenticator-data',
      signature: 'test-signature',
      userHandle: '',
      clientExtensionResults: <String?, Object?>{
        'prf': <String, Object?>{
          'results': <String, Object?>{'first': encodedPrfOutput},
        },
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

/// Fake WebAuthn relying party server.
class FakeWebAuthnRelyingParty implements WebAuthnRelyingParty {
  final List<String> events = [];
  final List<String> authenticationRequests = [];

  Object? registrationVerificationError;
  Object? authenticationVerificationError;

  Map<String, dynamic>? lastRegistrationCredential;
  Map<String, dynamic>? lastAuthenticationAssertion;

  @override
  Future<Map<String, dynamic>> beginRegistration({required String uid}) async {
    events.add('beginRegistration');

    return {
      'challenge': 'Y2hhbGxlbmdl',
      'rp': {'id': 'example.com', 'name': 'Relit'},
      'user': {
        'id': 'dGVzdC11c2Vy',
        'name': 'test@example.com',
        'displayName': 'Relit Test User',
      },
      'pubKeyCredParams': [
        {'type': 'public-key', 'alg': -7},
      ],
      'excludeCredentials': [],
      'authenticatorSelection': {'userVerification': 'required'},
      'timeout': 60000,
      'attestation': 'none',
    };
  }

  @override
  Future<void> verifyRegistration({
    required String uid,
    required Map<String, dynamic> credential,
  }) async {
    events.add('verifyRegistration');

    lastRegistrationCredential = credential;

    if (registrationVerificationError != null) {
      throw registrationVerificationError!;
    }
  }

  @override
  Future<Map<String, dynamic>> beginAuthentication({
    required String uid,
    required String credentialId,
  }) async {
    events.add('beginAuthentication');

    authenticationRequests.add(credentialId);

    return {
      'challenge': 'YXV0aC1jaGFsbGVuZ2U',
      'rpId': 'example.com',
      'allowCredentials': [
        {
          'type': 'public-key',
          'id': credentialId,
          'transports': ['internal'],
        },
      ],
      'userVerification': 'required',
      'timeout': 60000,
    };
  }

  @override
  Future<void> verifyAuthentication({
    required String uid,
    required String credentialId,
    required Map<String, dynamic> assertion,
  }) async {
    events.add('verifyAuthentication');

    lastAuthenticationAssertion = assertion;

    if (authenticationVerificationError != null) {
      throw authenticationVerificationError!;
    }
  }
}

/// In-memory fake keyring repository.
class FakeKeyringRepository implements KeyringRepository {
  final Map<String, Keyring> keyrings = {};
  final List<Keyring> savedKeyrings = [];

  final List<String> loadRequests = [];

  Object? saveError;

  @override
  Future<PersistedKeyring?> load({required String uid}) async {
    loadRequests.add(uid);

    final keyring = keyrings[uid];
    return keyring == null
        ? null
        : PersistedKeyring(keyring: keyring, revision: 1);
  }

  @override
  Future<int> save({
    required int? expectedRevision,
    required Keyring keyring,
  }) async {
    if (saveError != null) {
      throw saveError!;
    }

    keyrings[keyring.uid] = keyring;
    savedKeyrings.add(keyring);
    return (expectedRevision ?? 0) + 1;
  }
}
