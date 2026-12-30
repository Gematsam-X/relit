import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:relit/services/security/crypto_service.dart';
import 'package:relit/services/security/structured_data_crypto_service.dart';

void main() {
  late CryptoService cryptoService;
  late StructuredDataCryptoService structuredDataCryptoService;
  late MasterKey masterKey;

  const uid = 'test-user-123';
  const documentId = 'test-document-456';
  const revision = 1;

  const purpose = EncryptionPurpose.visitMetadata;

  const testData = <String, dynamic>{
    'title': 'Visita cardiologica',
    'location': 'Centro medico',
    'notes': 'Controllo periodico',
    'date': '2026-12-30',
    'completed': true,
    'details': {'doctor': 'Mario Rossi', 'specialty': 'Cardiologia'},
    'attachments': ['document-1', 'document-2'],
  };

  setUp(() async {
    cryptoService = CryptoService();

    structuredDataCryptoService = StructuredDataCryptoService(cryptoService);

    masterKey = await cryptoService.generateMasterKey();
  });

  group('Structured data encryption', () {
    test('Encrypts structured data successfully', () async {
      final encrypted = await structuredDataCryptoService.encryptMap(
        masterKey: masterKey,
        data: testData,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      expect(encrypted, isA<EncryptedPayload>());
    });

    test('Restores the original structured data', () async {
      final encrypted = await structuredDataCryptoService.encryptMap(
        masterKey: masterKey,
        data: testData,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      final decrypted = await structuredDataCryptoService.decryptMap(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      expect(decrypted, equals(testData));
    });

    test('Supports empty maps', () async {
      final encrypted = await structuredDataCryptoService.encryptMap(
        masterKey: masterKey,
        data: const {},
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      final decrypted = await structuredDataCryptoService.decryptMap(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      expect(decrypted, isEmpty);
    });

    test('Preserves Unicode characters', () async {
      const data = <String, dynamic>{
        'title': 'Visita specialistica',
        'notes': 'Esame completato correttamente.',
        'characters': 'à è ì ò ù €',
        'emoji': '🔐',
      };

      final encrypted = await structuredDataCryptoService.encryptMap(
        masterKey: masterKey,
        data: data,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      final decrypted = await structuredDataCryptoService.decryptMap(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      expect(decrypted, equals(data));
    });

    test('Returns an unmodifiable map', () async {
      final encrypted = await structuredDataCryptoService.encryptMap(
        masterKey: masterKey,
        data: testData,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      final decrypted = await structuredDataCryptoService.decryptMap(
        masterKey: masterKey,
        payload: encrypted,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      expect(
        () => decrypted['title'] = 'Modified title',
        throwsUnsupportedError,
      );
    });
  });

  group('Authenticated context', () {
    late EncryptedPayload encrypted;

    setUp(() async {
      encrypted = await structuredDataCryptoService.encryptMap(
        masterKey: masterKey,
        data: testData,
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );
    });

    test('Rejects a different user ID', () async {
      await expectLater(
        structuredDataCryptoService.decryptMap(
          masterKey: masterKey,
          payload: encrypted,
          uid: 'another-user',
          documentId: documentId,
          purpose: purpose,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different document ID', () async {
      await expectLater(
        structuredDataCryptoService.decryptMap(
          masterKey: masterKey,
          payload: encrypted,
          uid: uid,
          documentId: 'another-document',
          purpose: purpose,
          revision: revision,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different revision', () async {
      await expectLater(
        structuredDataCryptoService.decryptMap(
          masterKey: masterKey,
          payload: encrypted,
          uid: uid,
          documentId: documentId,
          purpose: purpose,
          revision: revision + 1,
        ),
        throwsA(anything),
      );
    });

    test('Rejects a different master key', () async {
      final anotherMasterKey = await cryptoService.generateMasterKey();

      await expectLater(
        structuredDataCryptoService.decryptMap(
          masterKey: anotherMasterKey,
          payload: encrypted,
          uid: uid,
          documentId: documentId,
          purpose: purpose,
          revision: revision,
        ),
        throwsA(anything),
      );
    });
  });

  group('Invalid input', () {
    test('Rejects an empty user ID', () async {
      await expectLater(
        structuredDataCryptoService.encryptMap(
          masterKey: masterKey,
          data: testData,
          uid: ' ',
          documentId: documentId,
          purpose: purpose,
          revision: revision,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects an empty document ID', () async {
      await expectLater(
        structuredDataCryptoService.encryptMap(
          masterKey: masterKey,
          data: testData,
          uid: uid,
          documentId: ' ',
          purpose: purpose,
          revision: revision,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects a revision equal to zero', () async {
      await expectLater(
        structuredDataCryptoService.encryptMap(
          masterKey: masterKey,
          data: testData,
          uid: uid,
          documentId: documentId,
          purpose: purpose,
          revision: 0,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects a negative revision', () async {
      await expectLater(
        structuredDataCryptoService.encryptMap(
          masterKey: masterKey,
          data: testData,
          uid: uid,
          documentId: documentId,
          purpose: purpose,
          revision: -1,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects decrypted JSON that is not an object', () async {
      final payload = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: utf8.encode('[1, 2, 3]'),
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      await expectLater(
        structuredDataCryptoService.decryptMap(
          masterKey: masterKey,
          payload: payload,
          uid: uid,
          documentId: documentId,
          purpose: purpose,
          revision: revision,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects malformed UTF-8 data', () async {
      final payload = await cryptoService.encryptBytes(
        masterKey: masterKey,
        clearText: [0xC3, 0x28],
        uid: uid,
        documentId: documentId,
        purpose: purpose,
        revision: revision,
      );

      await expectLater(
        structuredDataCryptoService.decryptMap(
          masterKey: masterKey,
          payload: payload,
          uid: uid,
          documentId: documentId,
          purpose: purpose,
          revision: revision,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
