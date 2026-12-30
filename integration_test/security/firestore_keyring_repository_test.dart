import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:relit/services/security/firestore_keyring_repository.dart';
import 'package:relit/services/security/keyring_service.dart';
import 'package:relit/services/security/master_key_protection_service.dart';

const String projectId = "demo-relit-firestore";

const String emulatorHost = "192.168.1.69";

const int authEmulatorPort = 9099;
const int firestoreEmulatorPort = 8080;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FirebaseApp app;
  late FirebaseAuth auth;
  late FirebaseFirestore firestore;
  late FirestoreKeyringRepository repository;

  setUpAll(() async {
    // Initialize an isolated Firebase app for emulator testing.
    app = await Firebase.initializeApp(
      name: 'relit-firestore-integration-test',
      options: const FirebaseOptions(
        apiKey: 'fake-api-key',
        appId: '1:123456789012:android:abcdef1234567890',
        messagingSenderId: '123456789012',
        projectId: projectId,
      ),
    );

    auth = FirebaseAuth.instanceFor(app: app);

    firestore = FirebaseFirestore.instanceFor(app: app);

    await auth.useAuthEmulator(emulatorHost, authEmulatorPort);

    firestore.useFirestoreEmulator(emulatorHost, firestoreEmulatorPort);

    repository = FirestoreKeyringRepository(firestore: firestore);
  });

  setUp(() async {
    await auth.signOut();
    await auth.signInAnonymously();
  });

  tearDown(() async {
    await auth.signOut();
  });

  testWidgets('Creates and loads a keyring', (tester) async {
    final uid = auth.currentUser!.uid;
    final keyring = createTestKeyring(uid);

    final revision = await repository.save(
      keyring: keyring,
      expectedRevision: null,
    );

    expect(revision, 1);

    final persisted = await repository.load(uid: uid);

    expect(persisted, isNotNull);
    expect(persisted!.revision, 1);
    expect(persisted.keyring.uid, uid);
    expect(persisted.keyring.masterKeyId, keyring.masterKeyId);
  });

  testWidgets('Updates a keyring and increments its revision', (tester) async {
    final uid = auth.currentUser!.uid;

    final initialKeyring = createTestKeyring(uid);

    await repository.save(keyring: initialKeyring, expectedRevision: null);

    final persisted = await repository.load(uid: uid);

    expect(persisted, isNotNull);

    final secondEnvelope = createTestEnvelope(
      uid: uid,
      credentialId: '$uid-credential-2',
      masterKeyId: initialKeyring.masterKeyId,
    );

    final updatedKeyring = persisted!.keyring.copyWith(
      envelopes: [...persisted.keyring.envelopes, secondEnvelope],
    );

    final newRevision = await repository.save(
      keyring: updatedKeyring,
      expectedRevision: persisted.revision,
    );

    expect(newRevision, 2);

    final updatedRecord = await repository.load(uid: uid);

    expect(updatedRecord, isNotNull);
    expect(updatedRecord!.revision, 2);
    expect(updatedRecord.keyring.envelopes.length, 2);
  });

  testWidgets('Rejects an update using a stale revision', (tester) async {
    final uid = auth.currentUser!.uid;
    final keyring = createTestKeyring(uid);

    await repository.save(keyring: keyring, expectedRevision: null);

    final persisted = await repository.load(uid: uid);

    expect(persisted, isNotNull);

    final secondEnvelope = createTestEnvelope(
      uid: uid,
      credentialId: '$uid-credential-2',
      masterKeyId: keyring.masterKeyId,
    );

    final updatedKeyring = persisted!.keyring.copyWith(
      envelopes: [...persisted.keyring.envelopes, secondEnvelope],
    );

    await repository.save(
      keyring: updatedKeyring,
      expectedRevision: persisted.revision,
    );

    await expectLater(
      repository.save(
        keyring: updatedKeyring,
        expectedRevision: persisted.revision,
      ),
      throwsA(isA<KeyringRevisionConflictException>()),
    );
  });

  testWidgets('Rejects duplicate keyring creation', (tester) async {
    final uid = auth.currentUser!.uid;
    final keyring = createTestKeyring(uid);

    await repository.save(keyring: keyring, expectedRevision: null);

    await expectLater(
      repository.save(keyring: keyring, expectedRevision: null),
      throwsA(isA<KeyringRevisionConflictException>()),
    );
  });

  testWidgets('Cannot create a keyring for another user', (tester) async {
    final keyring = createTestKeyring('another-user');

    await expectLater(
      repository.save(keyring: keyring, expectedRevision: null),
      throwsA(isA<FirebaseException>()),
    );
  });

  testWidgets('Cannot read another user keyring', (tester) async {
    await expectLater(
      repository.load(uid: 'another-user'),
      throwsA(isA<FirebaseException>()),
    );
  });
}

/// Creates a valid envelope containing dummy test bytes.
MasterKeyEnvelope createTestEnvelope({
  required String uid,
  required String credentialId,
  required String masterKeyId,
}) {
  return MasterKeyEnvelope(
    version: MasterKeyProtectionService.envelopeVersion,
    uid: uid,
    credentialId: credentialId,
    masterKeyId: masterKeyId,
    prfSalt: List.filled(32, 1),
    hkdfSalt: List.filled(32, 2),
    nonce: List.filled(12, 3),
    cipherText: List.filled(32, 4),
    mac: List.filled(16, 5),
  );
}

/// Creates a valid keyring containing one test envelope.
Keyring createTestKeyring(String uid) {
  const masterKeyId = 'integration-test-master-key';

  return Keyring(
    version: Keyring.currentVersion,
    uid: uid,
    masterKeyId: masterKeyId,
    envelopes: [
      createTestEnvelope(
        uid: uid,
        credentialId: '$uid-credential-1',
        masterKeyId: masterKeyId,
      ),
    ],
  );
}
