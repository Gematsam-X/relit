
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:relit/services/security/keyring_service.dart';
import 'package:relit/services/security/passkey_keyring_coordinator.dart';

/// Thrown when a keyring cannot be saved because its persistent
/// revision no longer matches the expected revision.
class KeyringRevisionConflictException implements Exception {
  const KeyringRevisionConflictException(this.message);

  final String message;

  @override
  String toString() => 'KeyringRevisionConflictException: $message';
}

/// Firestore implementation of the keyring persistence repository.
///
/// Only serialized keyring data is stored. Plaintext master keys
/// and PRF outputs are never sent to Firestore.
class FirestoreKeyringRepository implements KeyringRepository {
  FirestoreKeyringRepository({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Returns the document reference associated with one user.
  ///
  /// Document path:
  /// users/{uid}/security/keyring
  DocumentReference<Map<String, dynamic>> _documentFor(String uid) {
    _validateUid(uid);

    return _firestore
        .collection('users')
        .doc(uid)
        .collection('security')
        .doc('keyring');
  }

  /// Loads and validates a user's persisted keyring.
  ///
  /// Returns null when the document does not exist.
  @override
  Future<PersistedKeyring?> load({
    required String uid,
  }) async {
    final reference = _documentFor(uid);
    final snapshot = await reference.get();

    if (!snapshot.exists) {
      return null;
    }

    return _decodeSnapshot(
      snapshot: snapshot,
      expectedUid: uid,
    );
  }

  /// Saves a keyring using an atomic Firestore transaction.
  ///
  /// When [expectedRevision] is null, the document must not exist.
  /// Otherwise, its current revision must match the expected value.
  ///
  /// Creation starts at revision 1. Every successful update
  /// increments the revision by exactly one.
  @override
  Future<int> save({
    required Keyring keyring,
    required int? expectedRevision,
  }) async {
    keyring.validate();

    final uid = keyring.uid;
    final reference = _documentFor(uid);

    if (expectedRevision != null && expectedRevision < 1) {
      throw ArgumentError.value(
        expectedRevision,
        'expectedRevision',
        'Expected revision must be positive.',
      );
    }

    return _firestore.runTransaction<int>((transaction) async {
      final snapshot = await transaction.get(reference);

      final int newRevision;

      if (expectedRevision == null) {
        // Never overwrite an existing keyring during creation.
        if (snapshot.exists) {
          throw const KeyringRevisionConflictException(
            'A keyring already exists for this account.',
          );
        }

        newRevision = 1;
      } else {
        // An update requires an existing and valid keyring.
        if (!snapshot.exists) {
          throw const KeyringRevisionConflictException(
            'The keyring no longer exists.',
          );
        }

        final currentRecord = _decodeSnapshot(
          snapshot: snapshot,
          expectedUid: uid,
        );

        if (currentRecord.revision != expectedRevision) {
          throw KeyringRevisionConflictException(
            'Expected revision $expectedRevision, '
            'but found ${currentRecord.revision}.',
          );
        }

        newRevision = expectedRevision + 1;
      }

      // The write is committed atomically with the revision check.
      transaction.set(reference, {
        'uid': uid,
        'revision': newRevision,
        'keyring': keyring.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return newRevision;
    });
  }

  /// Converts a Firestore document into a validated keyring record.
  PersistedKeyring _decodeSnapshot({
    required DocumentSnapshot<Map<String, dynamic>> snapshot,
    required String expectedUid,
  }) {
    final data = snapshot.data();

    if (data == null) {
      throw const FormatException(
        'The stored keyring document has no data.',
      );
    }

    if (data['uid'] != expectedUid) {
      throw const FormatException(
        'The stored keyring belongs to a different user.',
      );
    }

    final revision = data['revision'];

    if (revision is! int || revision < 1) {
      throw const FormatException(
        'The stored keyring revision is invalid.',
      );
    }

    final rawKeyring = data['keyring'];

    if (rawKeyring is! Map) {
      throw const FormatException(
        'The stored keyring structure is invalid.',
      );
    }

    final keyringJson = <String, dynamic>{};

    for (final entry in rawKeyring.entries) {
      if (entry.key is! String) {
        throw const FormatException(
          'The stored keyring contains an invalid field name.',
        );
      }

      keyringJson[entry.key as String] = entry.value;
    }

    final keyring = Keyring.fromJson(keyringJson);
    keyring.validate();

    if (keyring.uid != expectedUid) {
      throw const FormatException(
        'The keyring identity does not match the document owner.',
      );
    }

    return PersistedKeyring(
      keyring: keyring,
      revision: revision,
    );
  }

  /// Validates a Firebase user identifier.
  void _validateUid(String uid) {
    if (uid.trim().isEmpty) {
      throw const FormatException(
        'User ID cannot be empty.',
      );
    }
  }
}
