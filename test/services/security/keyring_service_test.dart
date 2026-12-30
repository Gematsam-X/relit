
import 'package:flutter_test/flutter_test.dart';
import 'package:relit/services/security/crypto_service.dart';
import 'package:relit/services/security/keyring_service.dart';
import 'package:relit/services/security/master_key_protection_service.dart';

void main() {
  late CryptoService cryptoService;
  late MasterKeyProtectionService protectionService;
  late KeyringService keyringService;

  const uid = 'test-user-123';
  const credentialIdA = 'test-credential-a';
  const credentialIdB = 'test-credential-b';

  final prfOutputA = List<int>.generate(
    32,
    (index) => index + 1,
  );

  final prfOutputB = List<int>.generate(
    32,
    (index) => index + 33,
  );

  setUp(() {
    cryptoService = CryptoService();

    protectionService = MasterKeyProtectionService(
      cryptoService,
    );

    keyringService = KeyringService(
      cryptoService: cryptoService,
      protectionService: protectionService,
      masterKeyIdGenerator: () => 'test-master-key-id',
    );
  });

  Future<Keyring> createTestKeyring() async {
    final prfSalt = await keyringService.generatePrfSalt();

    return keyringService.createKeyring(
      uid: uid,
      credentialId: credentialIdA,
      prfSalt: prfSalt,
      prfOutput: prfOutputA,
    );
  }

  group('Keyring creation', () {
    test('Creates a keyring with one credential', () async {
      final keyring = await createTestKeyring();

      expect(keyring.version, Keyring.currentVersion);
      expect(keyring.uid, uid);
      expect(keyring.masterKeyId, 'test-master-key-id');

      expect(keyring.envelopes.length, 1);
      expect(keyring.credentialIds, [credentialIdA]);

      expect(keyringService.isUnlocked, isTrue);
      expect(keyringService.activeKeyring, same(keyring));
    });

    test('Rejects an empty user ID', () async {
      final prfSalt = await keyringService.generatePrfSalt();

      await expectLater(
        keyringService.createKeyring(
          uid: '',
          credentialId: credentialIdA,
          prfSalt: prfSalt,
          prfOutput: prfOutputA,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects invalid PRF material', () async {
      final prfSalt = await keyringService.generatePrfSalt();

      await expectLater(
        keyringService.createKeyring(
          uid: uid,
          credentialId: credentialIdA,
          prfSalt: prfSalt,
          prfOutput: List.filled(16, 1),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Does not create another keyring while unlocked', () async {
      await createTestKeyring();

      final prfSalt = await keyringService.generatePrfSalt();

      await expectLater(
        keyringService.createKeyring(
          uid: uid,
          credentialId: credentialIdB,
          prfSalt: prfSalt,
          prfOutput: prfOutputB,
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Keyring recovery', () {
    test('Restores the original master key', () async {
      final keyring = await createTestKeyring();

      final originalMasterKey = keyringService.unlockedMasterKey;

      final secondService = KeyringService(
        cryptoService: cryptoService,
        protectionService: protectionService,
      );

      final restoredMasterKey = await secondService.unlockKeyring(
        keyring: keyring,
        expectedUid: uid,
        credentialId: credentialIdA,
        prfOutput: prfOutputA,
      );

      const message = 'Keyring recovery test';

      final encrypted = await cryptoService.encryptBytes(
        masterKey: originalMasterKey,
        clearText: message.codeUnits,
        uid: uid,
        documentId: 'test-document',
        purpose: EncryptionPurpose.visitMetadata,
        revision: 1,
      );

      final decrypted = await cryptoService.decryptBytes(
        masterKey: restoredMasterKey,
        payload: encrypted,
        uid: uid,
        documentId: 'test-document',
        purpose: EncryptionPurpose.visitMetadata,
        revision: 1,
      );

      expect(String.fromCharCodes(decrypted), message);
      expect(secondService.isUnlocked, isTrue);
    });

    test('Rejects a different user ID', () async {
      final keyring = await createTestKeyring();

      final secondService = KeyringService(
        cryptoService: cryptoService,
        protectionService: protectionService,
      );

      await expectLater(
        secondService.unlockKeyring(
          keyring: keyring,
          expectedUid: 'another-user',
          credentialId: credentialIdA,
          prfOutput: prfOutputA,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects an unknown credential', () async {
      final keyring = await createTestKeyring();

      final secondService = KeyringService(
        cryptoService: cryptoService,
        protectionService: protectionService,
      );

      await expectLater(
        secondService.unlockKeyring(
          keyring: keyring,
          expectedUid: uid,
          credentialId: 'unknown-credential',
          prfOutput: prfOutputA,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('Rejects an incorrect PRF output', () async {
      final keyring = await createTestKeyring();

      final secondService = KeyringService(
        cryptoService: cryptoService,
        protectionService: protectionService,
      );

      await expectLater(
        secondService.unlockKeyring(
          keyring: keyring,
          expectedUid: uid,
          credentialId: credentialIdA,
          prfOutput: List.filled(32, 99),
        ),
        throwsA(anything),
      );
    });
  });

  group('Credential management', () {
    test('Adds another credential for the same master key', () async {
      final originalKeyring = await createTestKeyring();
      final originalMasterKeyId = originalKeyring.masterKeyId;

      final prfSalt = await keyringService.generatePrfSalt();

      final updatedKeyring = await keyringService.addCredential(
        credentialId: credentialIdB,
        prfSalt: prfSalt,
        prfOutput: prfOutputB,
      );

      expect(updatedKeyring.envelopes.length, 2);
      expect(
        updatedKeyring.credentialIds,
        containsAll([credentialIdA, credentialIdB]),
      );

      expect(updatedKeyring.masterKeyId, originalMasterKeyId);

      expect(
        updatedKeyring.envelopes.every(
          (envelope) => envelope.masterKeyId == originalMasterKeyId,
        ),
        isTrue,
      );
    });

    test('Rejects a duplicate credential', () async {
      await createTestKeyring();

      final prfSalt = await keyringService.generatePrfSalt();

      await expectLater(
        keyringService.addCredential(
          credentialId: credentialIdA,
          prfSalt: prfSalt,
          prfOutput: prfOutputA,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('Removes a credential while preserving another', () async {
      await createTestKeyring();

      final prfSalt = await keyringService.generatePrfSalt();

      await keyringService.addCredential(
        credentialId: credentialIdB,
        prfSalt: prfSalt,
        prfOutput: prfOutputB,
      );

      final updatedKeyring = keyringService.removeCredential(
        credentialIdA,
      );

      expect(updatedKeyring.envelopes.length, 1);
      expect(updatedKeyring.credentialIds, [credentialIdB]);
    });

    test('Does not allow removing the last credential', () async {
      await createTestKeyring();

      expect(
        () => keyringService.removeCredential(credentialIdA),
        throwsA(isA<StateError>()),
      );
    });

    test('Rejects removing an unknown credential', () async {
      await createTestKeyring();

      expect(
        () => keyringService.removeCredential('unknown-credential'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Keyring serialization', () {
    test('Serializes and restores the keyring', () async {
      final keyring = await createTestKeyring();

      final json = keyring.toJson();

      final restoredKeyring = Keyring.fromJson(json);

      expect(restoredKeyring.version, keyring.version);
      expect(restoredKeyring.uid, keyring.uid);
      expect(restoredKeyring.masterKeyId, keyring.masterKeyId);
      expect(restoredKeyring.credentialIds, keyring.credentialIds);

      expect(
        restoredKeyring.envelopes.first.toJson(),
        keyring.envelopes.first.toJson(),
      );
    });

    test('Rejects an invalid keyring structure', () {
      expect(
        () => Keyring.fromJson({
          'version': 1,
          'uid': uid,
          'masterKeyId': 'test-master-key-id',
          'envelopes': 'invalid',
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Locking', () {
    test('Locks the keyring and clears active references', () async {
      await createTestKeyring();

      keyringService.lock();

      expect(keyringService.isUnlocked, isFalse);
      expect(keyringService.activeKeyring, isNull);
      expect(keyringService.activeUid, isNull);
      expect(keyringService.activeMasterKeyId, isNull);

      expect(
        () => keyringService.unlockedMasterKey,
        throwsA(isA<StateError>()),
      );
    });

    test('Rejects adding a credential while locked', () async {
      await createTestKeyring();

      keyringService.lock();

      await expectLater(
        keyringService.addCredential(
          credentialId: credentialIdB,
          prfSalt: List.filled(32, 1),
          prfOutput: prfOutputB,
        ),
        throwsA(isA<StateError>()),
      );
    });
  });
}
