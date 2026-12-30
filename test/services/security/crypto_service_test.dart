import 'package:flutter_test/flutter_test.dart';
import 'package:relit/services/security/crypto_service.dart';

void main() {
  late CryptoService cryptoService;
  late MasterKey masterKey;

  const uid = 'test-user-123';
  const documentId = 'test-visit-456';
  const revision = 1;

  const originalText = 'Relit encryption test';

  setUp(() async {
    cryptoService = CryptoService();
    masterKey = await cryptoService.generateMasterKey();
  });

  group('Master Key', () {
    test('Generates a valid master key', () async {
      final exportedKey = await cryptoService.exportMasterKey(masterKey);

      expect(exportedKey.length, CryptoService.masterKeyLength);
    });

    test('Exports and restores the master key correctly', () async {
      final exportedKey = await cryptoService.exportMasterKey(masterKey);

      final restoredKey = await cryptoService.importMasterKey(exportedKey);

      final encrypted = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: originalText.codeUnits,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );

      final decrypted = await cryptoService.decryptBytes(
        masterKey: restoredKey,
        payload: encrypted,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );

      expect(String.fromCharCodes(decrypted), originalText);
    });

    test('Rejects an invalid master key length', () async {
      expect(
        () => cryptoService.importMasterKey(List.filled(16, 0)),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Encryption and decryption', () {
    test('Encrypts and decrypts data correctly', () async {
      final encrypted = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: originalText.codeUnits,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );

      final decrypted = await cryptoService.decryptBytes(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );

      expect(String.fromCharCodes(decrypted), originalText);
    });

    test('Uses different nonces for different encryptions', () async {
      final first = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: originalText.codeUnits,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );

      final second = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: originalText.codeUnits,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );

      expect(first.nonce, isNot(equals(second.nonce)));
    });

    test('Rejects a different master key', () async {
      final differentKey = await cryptoService.generateMasterKey();

      final encrypted = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: originalText.codeUnits,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );

      await expectLater(
        cryptoService.decryptBytes(
          masterKey: differentKey,
          payload: encrypted,
          uid: uid,
          documentId: documentId,
          purpose: EncryptionPurpose.visitMetadata,
          revision: revision,
        ),
        throwsA(anything),
      );
    });
  });

  group('Integrity verification', () {
    late EncryptedPayload encrypted;

    setUp(() async {
      encrypted = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: originalText.codeUnits,
        uid: uid,
        documentId: documentId,
        purpose: EncryptionPurpose.visitMetadata,
        revision: revision,
      );
    });

    test('Rejects modified ciphertext', () async {
      final modifiedCipherText = List<int>.from(encrypted.cipherText);

      modifiedCipherText[0] ^= 1;

      final modifiedPayload = EncryptedPayload(
        version: encrypted.version,
        nonce: encrypted.nonce,
        cipherText: modifiedCipherText,
        mac: encrypted.mac,
      );

      await expectLater(
        cryptoService.decryptBytes(
          masterKey: masterKey,
          payload: modifiedPayload,
          uid: uid,
          documentId: documentId,
          purpose: EncryptionPurpose.visitMetadata,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects modified authentication tag', () async {
      final modifiedMac = List<int>.from(encrypted.mac);

      modifiedMac[0] ^= 1;

      final modifiedPayload = EncryptedPayload(
        version: encrypted.version,
        nonce: encrypted.nonce,
        cipherText: encrypted.cipherText,
        mac: modifiedMac,
      );

      await expectLater(
        cryptoService.decryptBytes(
          masterKey: masterKey,
          payload: modifiedPayload,
          uid: uid,
          documentId: documentId,
          purpose: EncryptionPurpose.visitMetadata,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different user ID', () async {
      await expectLater(
        cryptoService.decryptBytes(
          masterKey: masterKey,
          payload: encrypted,
          uid: 'another-user',
          documentId: documentId,
          purpose: EncryptionPurpose.visitMetadata,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different document ID', () async {
      await expectLater(
        cryptoService.decryptBytes(
          masterKey: masterKey,
          payload: encrypted,
          uid: uid,
          documentId: 'another-document',
          purpose: EncryptionPurpose.visitMetadata,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different revision', () async {
      await expectLater(
        cryptoService.decryptBytes(
          masterKey: masterKey,
          payload: encrypted,
          uid: uid,
          documentId: documentId,
          purpose: EncryptionPurpose.visitMetadata,
          revision: revision + 1,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different encryption purpose', () async {
      await expectLater(
        cryptoService.decryptBytes(
          masterKey: masterKey,
          payload: encrypted,
          uid: uid,
          documentId: documentId,
          purpose: EncryptionPurpose.attachment,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects an unsupported encryption version', () async {
      final modifiedPayload = EncryptedPayload(
        version: 999,
        nonce: encrypted.nonce,
        cipherText: encrypted.cipherText,
        mac: encrypted.mac,
      );

      await expectLater(
        cryptoService.decryptBytes(
          masterKey: masterKey,
          payload: modifiedPayload,
          uid: uid,
          documentId: documentId,
          purpose: EncryptionPurpose.visitMetadata,
          revision: revision,
        ),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });
}
