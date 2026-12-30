import 'package:flutter_test/flutter_test.dart';

import 'package:relit/services/security/crypto_service.dart';
import 'package:relit/services/security/file_crypto_service.dart';

void main() {
  late CryptoService cryptoService;
  late FileCryptoService fileCryptoService;
  late MasterKey masterKey;

  const uid = 'test-user-123';
  const fileId = 'test-attachment-456';
  const revision = 0;

  // Simulated PDF header and binary content.
  final pdfBytes = <int>[
    0x25,
    0x50,
    0x44,
    0x46,
    0x2D,
    0x31,
    0x2E,
    0x37,
    0x0A,
    0x25,
    0xE2,
    0xE3,
    0xCF,
    0xD3,
    0x0A,
    0x31,
    0x20,
    0x30,
    20,
    30,
    40,
    0x00,
    0xFF,
    0x80,
    0x7F,
  ];

  setUp(() async {
    cryptoService = CryptoService();
    fileCryptoService = FileCryptoService(cryptoService);
    masterKey = await cryptoService.generateMasterKey();
  });

  group('File encryption', () {
    test('Encrypts binary file contents successfully', () async {
      final encrypted = await fileCryptoService.encryptFile(
        masterKey: masterKey,
        fileBytes: pdfBytes,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      expect(encrypted, isA<EncryptedPayload>());
      expect(encrypted.version, CryptoService.encryptionVersion);
      expect(encrypted.nonce, hasLength(CryptoService.nonceLength));
      expect(encrypted.mac, hasLength(16));
      expect(encrypted.cipherText, isNotEmpty);
    });

    test('Restores the original file bytes', () async {
      final encrypted = await fileCryptoService.encryptFile(
        masterKey: masterKey,
        fileBytes: pdfBytes,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      final decrypted = await fileCryptoService.decryptFile(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      expect(decrypted, equals(pdfBytes));
    });

    test('Supports empty files', () async {
      final encrypted = await fileCryptoService.encryptFile(
        masterKey: masterKey,
        fileBytes: [],
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      final decrypted = await fileCryptoService.decryptFile(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      expect(decrypted, isEmpty);
    });

    test('Supports arbitrary binary data', () async {
      final binaryData = List<int>.generate(256, (index) => index);

      final encrypted = await fileCryptoService.encryptFile(
        masterKey: masterKey,
        fileBytes: binaryData,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      final decrypted = await fileCryptoService.decryptFile(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      expect(decrypted, equals(binaryData));
    });

    test('Produces different ciphertexts for the same file', () async {
      final first = await fileCryptoService.encryptFile(
        masterKey: masterKey,
        fileBytes: pdfBytes,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      final second = await fileCryptoService.encryptFile(
        masterKey: masterKey,
        fileBytes: pdfBytes,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );

      expect(first.nonce, isNot(equals(second.nonce)));
      expect(first.cipherText, isNot(equals(second.cipherText)));
    });
  });

  group('Authenticated context', () {
    late EncryptedPayload encrypted;

    setUp(() async {
      encrypted = await fileCryptoService.encryptFile(
        masterKey: masterKey,
        fileBytes: pdfBytes,
        uid: uid,
        fileId: fileId,
        revision: revision,
      );
    });

    test('Rejects a different user ID', () async {
      await expectLater(
        fileCryptoService.decryptFile(
          masterKey: masterKey,
          payload: encrypted,
          uid: 'another-user',
          fileId: fileId,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different file ID', () async {
      await expectLater(
        fileCryptoService.decryptFile(
          masterKey: masterKey,
          payload: encrypted,
          uid: uid,
          fileId: 'another-file',
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different revision', () async {
      await expectLater(
        fileCryptoService.decryptFile(
          masterKey: masterKey,
          payload: encrypted,
          uid: uid,
          fileId: fileId,
          revision: revision + 1,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different master key', () async {
      final anotherMasterKey = await cryptoService.generateMasterKey();

      await expectLater(
        fileCryptoService.decryptFile(
          masterKey: anotherMasterKey,
          payload: encrypted,
          uid: uid,
          fileId: fileId,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects modified ciphertext', () async {
      final modifiedCipherText = List<int>.from(encrypted.cipherText);

      modifiedCipherText[0] ^= 0x01;

      final modifiedPayload = EncryptedPayload(
        version: encrypted.version,
        nonce: encrypted.nonce,
        cipherText: modifiedCipherText,
        mac: encrypted.mac,
      );

      await expectLater(
        fileCryptoService.decryptFile(
          masterKey: masterKey,
          payload: modifiedPayload,
          uid: uid,
          fileId: fileId,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a modified authentication tag', () async {
      final modifiedMac = List<int>.from(encrypted.mac);

      modifiedMac[0] ^= 0x01;

      final modifiedPayload = EncryptedPayload(
        version: encrypted.version,
        nonce: encrypted.nonce,
        cipherText: encrypted.cipherText,
        mac: modifiedMac,
      );

      await expectLater(
        fileCryptoService.decryptFile(
          masterKey: masterKey,
          payload: modifiedPayload,
          uid: uid,
          fileId: fileId,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a modified nonce', () async {
      final modifiedNonce = List<int>.from(encrypted.nonce);

      modifiedNonce[0] ^= 0x01;

      final modifiedPayload = EncryptedPayload(
        version: encrypted.version,
        nonce: modifiedNonce,
        cipherText: encrypted.cipherText,
        mac: encrypted.mac,
      );

      await expectLater(
        fileCryptoService.decryptFile(
          masterKey: masterKey,
          payload: modifiedPayload,
          uid: uid,
          fileId: fileId,
          revision: revision,
        ),
        throwsA(anything),
      );
    });
  });

  group('Invalid input', () {
    test('Rejects an empty user ID', () async {
      await expectLater(
        fileCryptoService.encryptFile(
          masterKey: masterKey,
          fileBytes: pdfBytes,
          uid: ' ',
          fileId: fileId,
          revision: revision,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects an empty file ID', () async {
      await expectLater(
        fileCryptoService.encryptFile(
          masterKey: masterKey,
          fileBytes: pdfBytes,
          uid: uid,
          fileId: ' ',
          revision: revision,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects a negative revision', () async {
      await expectLater(
        fileCryptoService.encryptFile(
          masterKey: masterKey,
          fileBytes: pdfBytes,
          uid: uid,
          fileId: fileId,
          revision: -1,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects invalid byte values', () async {
      await expectLater(
        fileCryptoService.encryptFile(
          masterKey: masterKey,
          fileBytes: [0, 1, 256, 3],
          uid: uid,
          fileId: fileId,
          revision: revision,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
