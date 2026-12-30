import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {
  after,
  before,
  beforeEach,
  test,
} from "node:test";

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";

import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  updateDoc,
} from "firebase/firestore";

const CURRENT_DIRECTORY = path.dirname(
  fileURLToPath(import.meta.url),
);

const PROJECT_ID = "demo-relit-firestore";

const RULES_PATH = path.resolve(
  CURRENT_DIRECTORY,
  "../../firestore.rules",
);

let testEnvironment;

/**
 * Creates a structurally valid envelope for security rules tests.
 * These are dummy values, not real cryptographic material.
 *
 * @param {string} uid - User ID.
 * @param {string} credentialId - Credential identifier.
 * @param {string} masterKeyId - Master key identifier.
 * @return {Object} A dummy master key envelope.
 */
function createEnvelope(uid, credentialId, masterKeyId) {
  const base64Url32 = `${"A".repeat(43)}=`;

  return {
    version: 2,
    uid,
    credentialId,
    masterKeyId,
    prfSalt: base64Url32,
    hkdfSalt: base64Url32,
    nonce: "A".repeat(16),
    cipherText: base64Url32,
    mac: `${"A".repeat(22)}==`,
  };
}

/**
 * Creates a keyring matching the current Dart JSON structure.
 *
 * @param {string} uid - User ID.
 * @param {string} masterKeyId - Master key identifier.
 * @param {boolean} includeSecondCredential - Whether to add a second credential
 * @return {Object} A test keyring.
 */
function createKeyring(
  uid,
  masterKeyId = "test-master-key",
  includeSecondCredential = false,
) {
  const envelopes = [
    createEnvelope(
      uid,
      `${uid}-credential-1`,
      masterKeyId,
    ),
  ];

  if (includeSecondCredential) {
    envelopes.push(
      createEnvelope(
        uid,
        `${uid}-credential-2`,
        masterKeyId,
      ),
    );
  }

  return {
    version: 1,
    uid,
    masterKeyId,
    envelopes,
  };
}

/**
 * Creates a Firestore document matching the repository format.
 *
 * @param {string} uid - User ID.
 * @param {number} revision - Keyring revision.
 * @param {Object} keyring - Keyring data.
 * @return {Object} A Firestore keyring document.
 */
function createKeyringDocument(
  uid,
  revision = 1,
  keyring = createKeyring(uid),
) {
  return {
    uid,
    revision,
    keyring,
    updatedAt: serverTimestamp(),
  };
}

/**
 * Returns the reference to one user's keyring document.
 *
 * @param {Object} db - Firestore database instance.
 * @param {string} uid - User ID.
 * @return {Object} Firestore document reference.
 */
function keyringReference(db, uid) {
  return doc(
    db,
    "users",
    uid,
    "security",
    "keyring",
  );
}

before(async () => {
  const rules = fs.readFileSync(RULES_PATH, "utf8");

  testEnvironment = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules,
    },
  });
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
});

after(async () => {
  if (testEnvironment) {
    await testEnvironment.cleanup();
  }
});

// -----------------------------------------------------------------------------
// Authentication and ownership
// -----------------------------------------------------------------------------

test("the owner can create and read their keyring", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  const reference = keyringReference(db, "alice");

  await assertSucceeds(
    setDoc(reference, createKeyringDocument("alice")),
  );

  const snapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(snapshot.exists(), true);
  assert.equal(snapshot.data().uid, "alice");
  assert.equal(snapshot.data().revision, 1);
});

test("an unauthenticated user cannot read a keyring", async () => {
  const aliceDb = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  await assertSucceeds(
    setDoc(
      keyringReference(aliceDb, "alice"),
      createKeyringDocument("alice"),
    ),
  );

  const anonymousDb = testEnvironment
    .unauthenticatedContext()
    .firestore();

  await assertFails(
    getDoc(keyringReference(anonymousDb, "alice")),
  );
});

test("an unauthenticated user cannot create a keyring", async () => {
  const db = testEnvironment
    .unauthenticatedContext()
    .firestore();

  await assertFails(
    setDoc(
      keyringReference(db, "alice"),
      createKeyringDocument("alice"),
    ),
  );
});

test("another user cannot read someone else's keyring", async () => {
  const aliceDb = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  await assertSucceeds(
    setDoc(
      keyringReference(aliceDb, "alice"),
      createKeyringDocument("alice"),
    ),
  );

  const bobDb = testEnvironment
    .authenticatedContext("bob")
    .firestore();

  await assertFails(
    getDoc(keyringReference(bobDb, "alice")),
  );
});

test("a user cannot create a keyring under another user's path", async () => {
  const aliceDb = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  await assertFails(
    setDoc(
      keyringReference(aliceDb, "bob"),
      createKeyringDocument("bob"),
    ),
  );
});

// -----------------------------------------------------------------------------
// Document validation
// -----------------------------------------------------------------------------

test("keyring creation must start at revision 1", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  await assertFails(
    setDoc(
      keyringReference(db, "alice"),
      createKeyringDocument("alice", 2),
    ),
  );
});

test("a keyring with a mismatched UID is rejected", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  await assertFails(
    setDoc(
      keyringReference(db, "alice"),
      createKeyringDocument(
        "alice",
        1,
        createKeyring("bob"),
      ),
    ),
  );
});

test("a keyring without envelopes is rejected", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  const invalidKeyring = {
    version: 1,
    uid: "alice",
    masterKeyId: "test-master-key",
    envelopes: [],
  };

  await assertFails(
    setDoc(
      keyringReference(db, "alice"),
      createKeyringDocument("alice", 1, invalidKeyring),
    ),
  );
});

test("unexpected top-level document fields are rejected", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  await assertFails(
    setDoc(
      keyringReference(db, "alice"),
      {
        ...createKeyringDocument("alice"),
        unexpectedField: true,
      },
    ),
  );
});

// -----------------------------------------------------------------------------
// Revision control
// -----------------------------------------------------------------------------

test("the owner can update the keyring with the next revision", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  const reference = keyringReference(db, "alice");

  await assertSucceeds(
    setDoc(reference, createKeyringDocument("alice")),
  );

  const updatedKeyring = createKeyring(
    "alice",
    "test-master-key",
    true,
  );

  await assertSucceeds(
    updateDoc(reference, {
      revision: 2,
      keyring: updatedKeyring,
      updatedAt: serverTimestamp(),
    }),
  );

  const snapshot = await assertSucceeds(
    getDoc(reference),
  );

  assert.equal(snapshot.data().revision, 2);
  assert.equal(
    snapshot.data().keyring.envelopes.length,
    2,
  );
});

test("an update cannot reuse the current revision", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  const reference = keyringReference(db, "alice");

  await assertSucceeds(
    setDoc(reference, createKeyringDocument("alice")),
  );

  await assertFails(
    updateDoc(reference, {
      revision: 1,
      updatedAt: serverTimestamp(),
    }),
  );
});

test("an update cannot skip a revision", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  const reference = keyringReference(db, "alice");

  await assertSucceeds(
    setDoc(reference, createKeyringDocument("alice")),
  );

  await assertFails(
    updateDoc(reference, {
      revision: 3,
      updatedAt: serverTimestamp(),
    }),
  );
});

test("the owner cannot change the master key identity", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  const reference = keyringReference(db, "alice");

  await assertSucceeds(
    setDoc(reference, createKeyringDocument("alice")),
  );

  await assertFails(
    updateDoc(reference, {
      revision: 2,
      keyring: createKeyring(
        "alice",
        "different-master-key",
      ),
      updatedAt: serverTimestamp(),
    }),
  );
});

// -----------------------------------------------------------------------------
// Restricted operations
// -----------------------------------------------------------------------------

test("an existing keyring cannot be overwritten by creating it again",
  async function() {
    const db = testEnvironment
      .authenticatedContext("alice")
      .firestore();

    const reference = keyringReference(db, "alice");

    await assertSucceeds(
      setDoc(reference, createKeyringDocument("alice"))
    );

    await assertFails(
      setDoc(reference, createKeyringDocument("alice"))
    );
  });

test("the owner cannot directly delete their keyring", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  const reference = keyringReference(db, "alice");

  await assertSucceeds(
    setDoc(reference, createKeyringDocument("alice")),
  );

  await assertFails(
    deleteDoc(reference),
  );
});

test("listing the security collection is denied", async () => {
  const db = testEnvironment
    .authenticatedContext("alice")
    .firestore();

  await assertFails(
    getDocs(
      collection(db, "users", "alice", "security"),
    ),
  );
});
