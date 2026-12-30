import 'package:flutter_test/flutter_test.dart';
import 'package:relit/services/security/crypto_service.dart';
import 'package:relit/services/security/master_key_protection_service.dart';

void main() {
  late CryptoService cryptoService;
  late MasterKeyProtectionService protectionService;

  late MasterKey masterKey;
  late MasterKeyEnvelope envelope;

  final prfOutput = List<int>.generate(32, (index) => index + 1);

  const uid = 'test-user-123';
  const credentialId = 'test-credential-456';
  const masterKeyId = 'test-master-key-789';

  setUp(() async {
    cryptoService = CryptoService();

    protectionService = MasterKeyProtectionService(cryptoService);

    masterKey = await cryptoService.generateMasterKey();

    final prfSalt = await protectionService.generatePrfSalt();

    envelope = await protectionService.protectMasterKey(
      masterKey: masterKey,
      prfOutput: prfOutput,
      prfSalt: prfSalt,
      uid: uid,
      credentialId: credentialId,
      masterKeyId: masterKeyId,
    );
  });

  group('Master key protection', () {
    test('Protects the master key successfully', () async {
      expect(envelope.version, MasterKeyProtectionService.envelopeVersion);
      expect(envelope.uid, uid);
      expect(envelope.credentialId, credentialId);
      expect(envelope.masterKeyId, masterKeyId);

      expect(envelope.prfSalt.length, 32);
      expect(envelope.hkdfSalt.length, 32);
      expect(envelope.nonce.length, 12);
      expect(envelope.cipherText.length, 32);
      expect(envelope.mac.length, 16);
    });

    test('rejects a modified PRF salt', () async {
      final modifiedPrfSalt = List<int>.from(envelope.prfSalt);
      modifiedPrfSalt[0] ^= 0x01;

      final tamperedEnvelope = MasterKeyEnvelope(
        version: envelope.version,
        uid: envelope.uid,
        credentialId: envelope.credentialId,
        masterKeyId: envelope.masterKeyId,
        prfSalt: modifiedPrfSalt,
        hkdfSalt: envelope.hkdfSalt,
        nonce: envelope.nonce,
        cipherText: envelope.cipherText,
        mac: envelope.mac,
      );

      await expectLater(
        protectionService.unlockMasterKey(
          envelope: tamperedEnvelope,
          prfOutput: prfOutput,
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(anything),
      );
    });

    test('rejects a modified HKDF salt', () async {
      final modifiedHkdfSalt = List<int>.from(envelope.hkdfSalt);
      modifiedHkdfSalt[0] ^= 0x01;

      final tamperedEnvelope = MasterKeyEnvelope(
        version: envelope.version,
        uid: envelope.uid,
        credentialId: envelope.credentialId,
        masterKeyId: envelope.masterKeyId,
        prfSalt: envelope.prfSalt,
        hkdfSalt: modifiedHkdfSalt,
        nonce: envelope.nonce,
        cipherText: envelope.cipherText,
        mac: envelope.mac,
      );

      await expectLater(
        protectionService.unlockMasterKey(
          envelope: tamperedEnvelope,
          prfOutput: prfOutput,
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(anything),
      );
    });

    test('Restores the original master key', () async {
      final restoredKey = await protectionService.unlockMasterKey(
        envelope: envelope,
        prfOutput: prfOutput,
        expectedUid: uid,
        expectedCredentialId: credentialId,
      );

      const message = 'Relit master key recovery test';

      final encrypted = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: message.codeUnits,
        uid: uid,
        documentId: 'test-document',
        purpose: EncryptionPurpose.visitMetadata,
        revision: 1,
      );

      final decrypted = await cryptoService.decryptBytes(
        masterKey: restoredKey,
        payload: encrypted,
        uid: uid,
        documentId: 'test-document',
        purpose: EncryptionPurpose.visitMetadata,
        revision: 1,
      );

      expect(String.fromCharCodes(decrypted), message);
    });

    test('Rejects an incorrect PRF output', () async {
      final incorrectPrf = List<int>.filled(32, 99);

      await expectLater(
        protectionService.unlockMasterKey(
          envelope: envelope,
          prfOutput: incorrectPrf,
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a PRF output with an invalid length', () async {
      await expectLater(
        protectionService.unlockMasterKey(
          envelope: envelope,
          prfOutput: List<int>.filled(16, 1),
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects a different user ID', () async {
      await expectLater(
        protectionService.unlockMasterKey(
          envelope: envelope,
          prfOutput: prfOutput,
          expectedUid: 'another-user',
          expectedCredentialId: credentialId,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects a different credential ID', () async {
      await expectLater(
        protectionService.unlockMasterKey(
          envelope: envelope,
          prfOutput: prfOutput,
          expectedUid: uid,
          expectedCredentialId: 'another-credential',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Envelope integrity', () {
    test('Rejects modified ciphertext', () async {
      final modifiedCipherText = List<int>.from(envelope.cipherText);

      modifiedCipherText[0] ^= 1;

      final modifiedEnvelope = MasterKeyEnvelope(
        version: envelope.version,
        uid: envelope.uid,
        credentialId: envelope.credentialId,
        masterKeyId: envelope.masterKeyId,
        prfSalt: envelope.prfSalt,
        hkdfSalt: envelope.hkdfSalt,
        nonce: envelope.nonce,
        cipherText: modifiedCipherText,
        mac: envelope.mac,
      );

      await expectLater(
        protectionService.unlockMasterKey(
          envelope: modifiedEnvelope,
          prfOutput: prfOutput,
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a modified authentication tag', () async {
      final modifiedMac = List<int>.from(envelope.mac);

      modifiedMac[0] ^= 1;

      final modifiedEnvelope = MasterKeyEnvelope(
        version: envelope.version,
        uid: envelope.uid,
        credentialId: envelope.credentialId,
        masterKeyId: envelope.masterKeyId,
        prfSalt: envelope.prfSalt,
        hkdfSalt: envelope.hkdfSalt,
        nonce: envelope.nonce,
        cipherText: envelope.cipherText,
        mac: modifiedMac,
      );

      await expectLater(
        protectionService.unlockMasterKey(
          envelope: modifiedEnvelope,
          prfOutput: prfOutput,
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a modified nonce', () async {
      final modifiedNonce = List<int>.from(envelope.nonce);

      modifiedNonce[0] ^= 1;

      final modifiedEnvelope = MasterKeyEnvelope(
        version: envelope.version,
        uid: envelope.uid,
        credentialId: envelope.credentialId,
        masterKeyId: envelope.masterKeyId,
        prfSalt: envelope.prfSalt,
        hkdfSalt: envelope.hkdfSalt,
        nonce: modifiedNonce,
        cipherText: envelope.cipherText,
        mac: envelope.mac,
      );

      await expectLater(
        protectionService.unlockMasterKey(
          envelope: modifiedEnvelope,
          prfOutput: prfOutput,
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(anything),
      );
    });

    test('Rejects an unsupported envelope version', () async {
      final modifiedEnvelope = MasterKeyEnvelope(
        version: 999,
        uid: envelope.uid,
        credentialId: envelope.credentialId,
        masterKeyId: envelope.masterKeyId,
        prfSalt: envelope.prfSalt,
        hkdfSalt: envelope.hkdfSalt,
        nonce: envelope.nonce,
        cipherText: envelope.cipherText,
        mac: envelope.mac,
      );

      await expectLater(
        protectionService.unlockMasterKey(
          envelope: modifiedEnvelope,
          prfOutput: prfOutput,
          expectedUid: uid,
          expectedCredentialId: credentialId,
        ),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });

  group('Envelope serialization', () {
    test('Serializes and deserializes the envelope', () {
      final json = envelope.toJson();

      final restoredEnvelope = MasterKeyEnvelope.fromJson(json);

      expect(restoredEnvelope.version, envelope.version);
      expect(restoredEnvelope.uid, envelope.uid);
      expect(restoredEnvelope.credentialId, envelope.credentialId);
      expect(restoredEnvelope.masterKeyId, envelope.masterKeyId);

      expect(restoredEnvelope.prfSalt, envelope.prfSalt);
      expect(restoredEnvelope.hkdfSalt, envelope.hkdfSalt);
      expect(restoredEnvelope.nonce, envelope.nonce);
      expect(restoredEnvelope.cipherText, envelope.cipherText);
      expect(restoredEnvelope.mac, envelope.mac);
    });

    test('Rejects an invalid JSON envelope', () {
      expect(
        () => MasterKeyEnvelope.fromJson({
          'version': MasterKeyProtectionService.envelopeVersion,
          'uid': uid,
          'credentialId': credentialId,
          'masterKeyId': masterKeyId,
          'prfSalt': 'invalid',
          'hkdfSalt': 'invalid',
          'nonce': 'invalid',
          'cipherText': 'invalid',
          'mac': 'invalid',
        }),
        throwsA(anything),
      );
    });

    test('Rejects an invalid nonce length', () {
      expect(
        () => MasterKeyEnvelope(
          version: MasterKeyProtectionService.envelopeVersion,
          uid: uid,
          credentialId: credentialId,
          masterKeyId: masterKeyId,
          prfSalt: List.filled(32, 1),
          hkdfSalt: List.filled(32, 2),
          nonce: List.filled(8, 3),
          cipherText: List.filled(32, 4),
          mac: List.filled(16, 5),
        ).validate(),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
