"use strict";

const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { before, after, test } = require("node:test");

const { initializeApp, deleteApp } = require("firebase-admin/app");

const { getFirestore, Timestamp } = require("firebase-admin/firestore");

// -----------------------------------------------------------------------------
// Configuration
// -----------------------------------------------------------------------------

// Use an isolated Firebase demo project.
// Never run this suite against the production project.
const PROJECT_ID = "demo-relit-test";

const FUNCTIONS_URL = `http://127.0.0.1:5001/${PROJECT_ID}/us-central1`;

const AUTH_URL = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1";

const MAX_CALLABLE_PAYLOAD_BYTES = 512 * 1024;
const MAX_AUTHENTICATOR_TRANSPORTS = 8;

const FUNCTION_NAMES = new Set([
  "beginPasskeyRegistration",
  "verifyPasskeyRegistration",
  "beginPasskeyAuthentication",
  "verifyPasskeyAuthentication",
]);

const CHALLENGE_COLLECTION = "webauthnChallenges";
const CREDENTIAL_COLLECTION = "webauthnCredentials";

// Configure emulator connections before initializing Firebase Admin.
process.env.GCLOUD_PROJECT = PROJECT_ID;
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080";

const adminApp = initializeApp(
  { projectId: PROJECT_ID },
  `security-tests-${process.pid}`,
);

const db = getFirestore(adminApp);

// -----------------------------------------------------------------------------
// Test state and cleanup tracking
// -----------------------------------------------------------------------------

const createdUsers = [];
const createdDocuments = new Map();

let userA;
let userB;

/**
 * Tracks a Firestore document for cleanup.
 *
 * @param {FirebaseFirestore.DocumentReference} ref Document reference.
 * @return {FirebaseFirestore.DocumentReference} The same reference.
 */
function trackDocument(ref) {
  createdDocuments.set(ref.path, ref);
  return ref;
}

// -----------------------------------------------------------------------------
// HTTP helpers
// -----------------------------------------------------------------------------

/**
 * Reads an HTTP response as JSON.
 *
 * Produces a useful error when the emulator returns non-JSON content.
 *
 * @param {Response} response HTTP response.
 * @return {Promise<object>} Parsed response body.
 */
async function readJson(response) {
  const text = await response.text();

  if (text.length === 0) {
    return {};
  }

  try {
    return JSON.parse(text);
  } catch {
    return {
      rawResponse: text,
    };
  }
}

/**
 * Creates a test user in the Firebase Authentication emulator.
 *
 * @param {string} label Test user label.
 * @return {Promise<{uid: string, token: string}>}
 */
async function createUser(label) {
  const email = `${label}-${crypto.randomUUID()}@example.test`;

  const response = await fetch(`${AUTH_URL}/accounts:signUp?key=fake-api-key`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      email,
      password: "TestPassword123!",
      returnSecureToken: true,
    }),
    signal: AbortSignal.timeout(15_000),
  });

  const result = await readJson(response);

  assert.equal(
    response.ok,
    true,
    `Unable to create test user: ${JSON.stringify(result)}`,
  );

  assert.equal(typeof result.localId, "string");
  assert.equal(typeof result.idToken, "string");

  const user = {
    uid: result.localId,
    token: result.idToken,
  };

  createdUsers.push(user);

  return user;
}

/**
 * Calls a Firebase callable function through the Functions emulator.
 *
 * Only known Relit functions can be called through this helper.
 *
 * @param {string} name Function name.
 * @param {string|null} token Firebase ID token.
 * @param {unknown} data Callable payload.
 * @return {Promise<unknown>} Callable result.
 */
async function callFunction(name, token, data) {
  assert.ok(FUNCTION_NAMES.has(name), `Unknown callable function: ${name}`);

  assert.ok(
    token === null || typeof token === "string",
    "Token must be a string or null.",
  );

  const headers = {
    "Content-Type": "application/json",
  };

  if (token !== null) {
    headers.Authorization = `Bearer ${token}`;
  }

  const response = await fetch(`${FUNCTIONS_URL}/${name}`, {
    method: "POST",
    headers,
    body: JSON.stringify({ data }),
    signal: AbortSignal.timeout(20_000),
  });

  const body = await readJson(response);

  if (!response.ok || body.error) {
    const error = new Error(
      body.error?.message ?? body.rawResponse ?? `HTTP ${response.status}`,
    );

    error.code =
      body.error?.status ?? body.error?.code ?? `HTTP_${response.status}`;

    throw error;
  }

  assert.ok(
    Object.prototype.hasOwnProperty.call(body, "result"),
    `Callable response does not contain a result: ${JSON.stringify(body)}`,
  );

  return body.result;
}

/**
 * Checks that a callable rejects a request with the expected error.
 *
 * @param {Function} operation Function invocation.
 * @param {string} expectedCode Expected Firebase error code.
 */
async function expectError(operation, expectedCode) {
  await assert.rejects(operation(), (error) => {
    assert.ok(error instanceof Error);

    assert.equal(
      error.code,
      expectedCode,
      `Expected ${expectedCode}, received ${error.code}: ${error.message}`,
    );

    return true;
  });
}

// -----------------------------------------------------------------------------
// WebAuthn test data helpers
// -----------------------------------------------------------------------------

/**
 * Generates a random WebAuthn credential identifier.
 *
 * @return {string} Base64URL credential identifier.
 */
function randomCredentialId() {
  return crypto.randomBytes(32).toString("base64url");
}

/**
 * Calculates the Firestore document ID used for a credential.
 *
 * @param {string} credentialId Credential identifier.
 * @return {string} SHA-256 hexadecimal document ID.
 */
function getCredentialDocumentId(credentialId) {
  return crypto.createHash("sha256").update(credentialId).digest("hex");
}

/**
 * Returns the reference to a user's WebAuthn challenge.
 *
 * @param {string} uid Firebase user ID.
 * @param {string} challengeId Challenge document ID.
 * @return {FirebaseFirestore.DocumentReference}
 */
function getChallengeReference(uid, challengeId) {
  return db
    .collection("users")
    .doc(uid)
    .collection(CHALLENGE_COLLECTION)
    .doc(challengeId);
}

/**
 * Creates a WebAuthn challenge document for testing.
 *
 * @param {string} uid Firebase user ID.
 * @param {string} challengeId Challenge document ID.
 * @param {object} overrides Additional challenge fields.
 * @return {Promise<FirebaseFirestore.DocumentReference>}
 */
async function createChallenge(uid, challengeId, overrides = {}) {
  const ref = getChallengeReference(uid, challengeId);

  await ref.set({
    challenge: crypto.randomBytes(32).toString("base64url"),
    webAuthnUserId: "test-user-handle",
    rpId: "relit-614f8.web.app",
    createdAt: Timestamp.now(),
    expiresAt: Timestamp.fromMillis(Date.now() + 60_000),
    ...overrides,
  });

  trackDocument(ref);

  return ref;
}

/**
 * Creates a WebAuthn credential document for testing.
 *
 * Overrides are useful for testing malformed or corrupted records.
 *
 * @param {string} uid Owner UID.
 * @param {string} credentialId Credential identifier.
 * @param {object} overrides Additional credential fields.
 * @return {Promise<{ref: object, documentId: string}>}
 */
async function createCredential(uid, credentialId, overrides = {}) {
  const documentId = getCredentialDocumentId(credentialId);

  const ref = db.collection(CREDENTIAL_COLLECTION).doc(documentId);

  await ref.set({
    uid,
    credentialId,
    publicKey: "AQIDBA",
    counter: 0,
    transports: ["internal"],
    webAuthnUserId: "test-user-handle",
    rpId: "relit-614f8.web.app",
    ...overrides,
  });

  trackDocument(ref);

  return {
    ref,
    documentId,
  };
}

/**
 * Creates a structurally valid but cryptographically fake registration
 * response. These fields are sufficient for testing validation paths that
 * execute before cryptographic WebAuthn verification.
 *
 * @param {object} overrides Additional response fields.
 * @return {object} Registration response.
 */
function makeRegistrationResponse(overrides = {}) {
  const id = "AQIDBA";

  return {
    id,
    rawId: id,
    clientDataJSON: "AA",
    attestationObject: "AA",
    transports: ["internal"],
    ...overrides,
  };
}

/**
 * Creates a structurally valid but cryptographically fake authentication
 * response. These fields are sufficient for testing validation paths that
 * execute before cryptographic WebAuthn verification.
 *
 * @param {object} overrides Additional response fields.
 * @return {object} Authentication response.
 */
function makeAuthenticationResponse(overrides = {}) {
  const id = "AQIDBA";

  return {
    id,
    rawId: id,
    clientDataJSON: "AA",
    authenticatorData: "AA",
    signature: "AA",
    userHandle: "",
    ...overrides,
  };
}

// -----------------------------------------------------------------------------
// Emulator lifecycle
// -----------------------------------------------------------------------------

before(async () => {
  userA = await createUser("security-a");
  userB = await createUser("security-b");
});

after(async () => {
  const cleanupErrors = [];

  // Delete every Firestore document created by this suite.
  for (const ref of createdDocuments.values()) {
    try {
      await ref.delete();
    } catch (error) {
      cleanupErrors.push(error);
    }
  }

  // Delete every Authentication emulator user created by this suite.
  for (const user of createdUsers) {
    try {
      const response = await fetch(
        `${AUTH_URL}/accounts:delete?key=fake-api-key`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            idToken: user.token,
          }),
          signal: AbortSignal.timeout(15_000),
        },
      );

      const body = await readJson(response);

      if (!response.ok) {
        cleanupErrors.push(
          new Error(
            `Unable to delete test user ${user.uid}: ${JSON.stringify(body)}`,
          ),
        );
      }
    } catch (error) {
      cleanupErrors.push(error);
    }
  }

  try {
    await deleteApp(adminApp);
  } catch (error) {
    cleanupErrors.push(error);
  }

  if (cleanupErrors.length > 0) {
    throw new AggregateError(
      cleanupErrors,
      "One or more security test cleanup operations failed.",
    );
  }
});

// -----------------------------------------------------------------------------
// Security test suite
// -----------------------------------------------------------------------------

test("RELIT SECURITY TESTS", async (t) => {
  // ===========================================================================
  // GROUP A - Authentication and identity
  // ===========================================================================

  await t.test("GROUP A - Authentication and identity", async (t) => {
    const functions = [...FUNCTION_NAMES];

    for (const name of functions) {
      await t.test(`${name} rejects unauthenticated requests`, async () => {
        await expectError(
          () => callFunction(name, null, {}),
          "UNAUTHENTICATED",
        );
      });
    }
    // This only works in production.
    // await t.test(
    //   "Invalid Firebase ID token is rejected",
    //   async () => {
    //     await expectError(
    //       () => callFunction(
    //         "beginPasskeyRegistration",
    //         "this-is-not-a-valid-firebase-token",
    //         {},
    //       ),
    //       "UNAUTHENTICATED",
    //     );
    //   },
    // );

    await t.test(
      "A valid user token is accepted for registration options",
      async () => {
        const result = await callFunction(
          "beginPasskeyRegistration",
          userA.token,
          {},
        );

        assert.equal(typeof result.challengeId, "string");
        assert.equal(typeof result.options.challenge, "string");
      },
    );
  });

  // ===========================================================================
  // GROUP B - Passkey registration
  // ===========================================================================

  await t.test("GROUP B - Registration", async (t) => {
    await t.test(
      "Registration options are generated and persisted",
      async () => {
        const result = await callFunction(
          "beginPasskeyRegistration",
          userA.token,
          {},
        );

        assert.equal(typeof result.challengeId, "string");

        assert.match(result.challengeId, /^[A-Za-z0-9_-]{1,128}$/);

        assert.equal(typeof result.options.challenge, "string");
        assert.ok(result.options.challenge.length > 0);

        assert.equal(result.options.rp.id, "relit-614f8.web.app");

        assert.equal(
          result.options.authenticatorSelection.userVerification,
          "required",
        );

        const ref = trackDocument(
          getChallengeReference(userA.uid, result.challengeId),
        );

        const snapshot = await ref.get();

        assert.equal(snapshot.exists, true);

        const challenge = snapshot.data();

        assert.equal(challenge.challenge, result.options.challenge);

        assert.equal(challenge.rpId, "relit-614f8.web.app");

        assert.equal(challenge.webAuthnUserId, result.options.user.id);

        assert.ok(challenge.expiresAt instanceof Timestamp);

        assert.ok(
          challenge.expiresAt.toMillis() > Date.now(),
          "Registration challenge must expire in the future.",
        );

        // A challenge belonging to one user must not exist under another UID.
        const foreignSnapshot = await getChallengeReference(
          userB.uid,
          result.challengeId,
        ).get();

        assert.equal(foreignSnapshot.exists, false);
      },
    );

    await t.test(
      "Malformed registration challenge ID is rejected",
      async () => {
        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId: "../other-user",
              response: makeRegistrationResponse(),
            }),
          "INVALID_ARGUMENT",
        );
      },
    );

    await t.test("Unknown registration challenge is rejected", async () => {
      await expectError(
        () =>
          callFunction("verifyPasskeyRegistration", userA.token, {
            challengeId: `unknown-${crypto.randomUUID()}`,
            response: {},
          }),
        "NOT_FOUND",
      );
    });

    await t.test("Expired registration challenge is rejected", async () => {
      const challengeId = `expired-reg-${crypto.randomUUID()}`;

      await createChallenge(userA.uid, challengeId, {
        expiresAt: Timestamp.fromMillis(Date.now() - 10_000),
      });

      await expectError(
        () =>
          callFunction("verifyPasskeyRegistration", userA.token, {
            challengeId,
            response: {},
          }),
        "DEADLINE_EXCEEDED",
      );

      // Failed verification must not silently consume the challenge.
      const snapshot = await getChallengeReference(
        userA.uid,
        challengeId,
      ).get();

      assert.equal(snapshot.exists, true);
    });

    await t.test(
      "Another user cannot use a registration challenge",
      async () => {
        const challengeId = `foreign-reg-${crypto.randomUUID()}`;

        await createChallenge(userB.uid, challengeId);

        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId,
              response: {},
            }),
          "NOT_FOUND",
        );

        const ownerSnapshot = await getChallengeReference(
          userB.uid,
          challengeId,
        ).get();

        assert.equal(ownerSnapshot.exists, true);
      },
    );

    await t.test(
      "Registration challenge with an incorrect RP ID is rejected",
      async () => {
        const challengeId = `wrong-rp-reg-${crypto.randomUUID()}`;

        await createChallenge(userA.uid, challengeId, {
          rpId: "attacker.example",
        });

        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId,
              response: {},
            }),
          "DEADLINE_EXCEEDED",
        );
      },
    );

    await t.test(
      "Registration challenge with invalid expiry data is rejected",
      async () => {
        const challengeId = `invalid-expiry-${crypto.randomUUID()}`;

        await createChallenge(userA.uid, challengeId, {
          expiresAt: "not-a-timestamp",
        });

        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId,
              response: {},
            }),
          "DEADLINE_EXCEEDED",
        );
      },
    );

    await t.test(
      "PRF extension results are rejected during registration",
      async () => {
        const challengeId = `prf-reg-${crypto.randomUUID()}`;

        const challengeRef = await createChallenge(userA.uid, challengeId);

        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId,
              response: makeRegistrationResponse({
                clientExtensionResults: {
                  prf: {
                    results: {
                      first: "test-secret",
                    },
                  },
                },
              }),
            }),
          "INVALID_ARGUMENT",
        );

        // PRF data must be rejected without deleting the pending challenge.
        const snapshot = await challengeRef.get();

        assert.equal(snapshot.exists, true);
      },
    );

    await t.test(
      "Mismatched registration credential IDs are rejected",
      async () => {
        const challengeId = `mismatched-id-${crypto.randomUUID()}`;

        const challengeRef = await createChallenge(userA.uid, challengeId);

        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId,
              response: makeRegistrationResponse({
                id: "AQIDBA",
                rawId: "DIFFERENT",
              }),
            }),
          "INVALID_ARGUMENT",
        );

        const snapshot = await challengeRef.get();

        assert.equal(snapshot.exists, true);
      },
    );
  });

  // ===========================================================================
  // GROUP C - Passkey authentication
  // ===========================================================================

  await t.test("GROUP C - Authentication", async (t) => {
    await t.test(
      "An owner can start authentication with their own credential",
      async () => {
        const credentialId = randomCredentialId();

        const credential = await createCredential(userA.uid, credentialId);

        const result = await callFunction(
          "beginPasskeyAuthentication",
          userA.token,
          { credentialId },
        );

        assert.equal(typeof result.challengeId, "string");
        assert.equal(typeof result.options.challenge, "string");

        assert.equal(result.options.allowCredentials.length, 1);

        assert.equal(result.options.allowCredentials[0].id, credentialId);

        assert.equal(result.options.userVerification, "required");

        const challengeRef = trackDocument(
          getChallengeReference(userA.uid, result.challengeId),
        );

        const snapshot = await challengeRef.get();

        assert.equal(snapshot.exists, true);

        const challenge = snapshot.data();

        assert.equal(challenge.challenge, result.options.challenge);

        assert.equal(challenge.credentialDocumentId, credential.documentId);

        assert.equal(challenge.rpId, "relit-614f8.web.app");

        assert.ok(challenge.expiresAt instanceof Timestamp);
        assert.ok(challenge.expiresAt.toMillis() > Date.now());
      },
    );

    await t.test(
      "Another user cannot start authentication with a foreign credential",
      async () => {
        const credentialId = randomCredentialId();

        await createCredential(userB.uid, credentialId);

        await expectError(
          () =>
            callFunction("beginPasskeyAuthentication", userA.token, {
              credentialId,
            }),
          "NOT_FOUND",
        );
      },
    );

    await t.test("Unknown credential is rejected", async () => {
      const credentialId = randomCredentialId();

      await expectError(
        () =>
          callFunction("beginPasskeyAuthentication", userA.token, {
            credentialId,
          }),
        "NOT_FOUND",
      );
    });

    await t.test("Invalid credential identifier is rejected", async () => {
      const invalidIdentifiers = [
        "invalid credential id!",
        "../another-user",
        "credential/with/slashes",
        "",
      ];

      for (const credentialId of invalidIdentifiers) {
        await expectError(
          () =>
            callFunction("beginPasskeyAuthentication", userA.token, {
              credentialId,
            }),
          "INVALID_ARGUMENT",
        );
      }
    });

    await t.test("Oversized credential identifier is rejected", async () => {
      await expectError(
        () =>
          callFunction("beginPasskeyAuthentication", userA.token, {
            credentialId: "A".repeat(2049),
          }),
        "INVALID_ARGUMENT",
      );
    });

    await t.test("Credential with an invalid counter is rejected", async () => {
      const credentialId = randomCredentialId();

      await createCredential(userA.uid, credentialId, { counter: -1 });

      await expectError(
        () =>
          callFunction("beginPasskeyAuthentication", userA.token, {
            credentialId,
          }),
        "NOT_FOUND",
      );
    });

    await t.test(
      "Credential with a non-integer counter is rejected",
      async () => {
        const credentialId = randomCredentialId();

        await createCredential(userA.uid, credentialId, { counter: 1.5 });

        await expectError(
          () =>
            callFunction("beginPasskeyAuthentication", userA.token, {
              credentialId,
            }),
          "NOT_FOUND",
        );
      },
    );

    await t.test(
      "Credential with a mismatched stored ID is rejected",
      async () => {
        const credentialId = randomCredentialId();

        await createCredential(userA.uid, credentialId, {
          credentialId: "different-credential",
        });

        await expectError(
          () =>
            callFunction("beginPasskeyAuthentication", userA.token, {
              credentialId,
            }),
          "NOT_FOUND",
        );
      },
    );

    await t.test("Expired authentication challenge is rejected", async () => {
      const credentialId = randomCredentialId();

      const documentId = getCredentialDocumentId(credentialId);
      const challengeId = `expired-auth-${crypto.randomUUID()}`;

      await createChallenge(userA.uid, challengeId, {
        credentialDocumentId: documentId,
        expiresAt: Timestamp.fromMillis(Date.now() - 10_000),
      });

      await expectError(
        () =>
          callFunction("verifyPasskeyAuthentication", userA.token, {
            challengeId,
            response: makeAuthenticationResponse({
              id: credentialId,
              rawId: credentialId,
            }),
          }),
        "DEADLINE_EXCEEDED",
      );

      const snapshot = await getChallengeReference(
        userA.uid,
        challengeId,
      ).get();

      assert.equal(snapshot.exists, true);
    });

    await t.test("Unknown authentication challenge is rejected", async () => {
      const credentialId = randomCredentialId();

      await expectError(
        () =>
          callFunction("verifyPasskeyAuthentication", userA.token, {
            challengeId: `unknown-auth-${crypto.randomUUID()}`,
            response: makeAuthenticationResponse({
              id: credentialId,
              rawId: credentialId,
            }),
          }),
        "NOT_FOUND",
      );
    });

    await t.test(
      "Another user cannot use an authentication challenge",
      async () => {
        const credentialId = randomCredentialId();
        const challengeId = `foreign-auth-${crypto.randomUUID()}`;

        await createChallenge(userB.uid, challengeId, {
          credentialDocumentId: getCredentialDocumentId(credentialId),
        });

        await expectError(
          () =>
            callFunction("verifyPasskeyAuthentication", userA.token, {
              challengeId,
              response: makeAuthenticationResponse({
                id: credentialId,
                rawId: credentialId,
              }),
            }),
          "NOT_FOUND",
        );

        const ownerSnapshot = await getChallengeReference(
          userB.uid,
          challengeId,
        ).get();

        assert.equal(ownerSnapshot.exists, true);
      },
    );

    await t.test(
      "Authentication challenge bound to another credential is rejected",
      async () => {
        const credentialId = randomCredentialId();
        const otherCredentialId = randomCredentialId();

        const challengeId = `wrong-credential-${crypto.randomUUID()}`;

        await createChallenge(userA.uid, challengeId, {
          credentialDocumentId: getCredentialDocumentId(otherCredentialId),
        });

        await expectError(
          () =>
            callFunction("verifyPasskeyAuthentication", userA.token, {
              challengeId,
              response: makeAuthenticationResponse({
                id: credentialId,
                rawId: credentialId,
              }),
            }),
          "DEADLINE_EXCEEDED",
        );
      },
    );

    await t.test("Incorrect WebAuthn user handle is rejected", async () => {
      const credentialId = randomCredentialId();
      const challengeId = `wrong-handle-${crypto.randomUUID()}`;

      const credential = await createCredential(userA.uid, credentialId);

      const challengeRef = await createChallenge(userA.uid, challengeId, {
        credentialDocumentId: credential.documentId,
      });

      await expectError(
        () =>
          callFunction("verifyPasskeyAuthentication", userA.token, {
            challengeId,
            response: makeAuthenticationResponse({
              id: credentialId,
              rawId: credentialId,
              userHandle: "another-user-handle",
            }),
          }),
        "PERMISSION_DENIED",
      );

      // A rejected assertion must not consume the challenge.
      const snapshot = await challengeRef.get();

      assert.equal(snapshot.exists, true);
    });

    await t.test(
      "PRF extension results are rejected during authentication",
      async () => {
        await expectError(
          () =>
            callFunction("verifyPasskeyAuthentication", userA.token, {
              challengeId: "unused-challenge",
              response: makeAuthenticationResponse({
                clientExtensionResults: {
                  prf: {
                    results: {
                      first: "test-secret",
                    },
                  },
                },
              }),
            }),
          "INVALID_ARGUMENT",
        );
      },
    );

    await t.test(
      "Mismatched authentication credential IDs are rejected",
      async () => {
        await expectError(
          () =>
            callFunction("verifyPasskeyAuthentication", userA.token, {
              challengeId: "unused-challenge",
              response: makeAuthenticationResponse({
                id: "AQIDBA",
                rawId: "DIFFERENT",
              }),
            }),
          "INVALID_ARGUMENT",
        );
      },
    );

    await t.test("Malformed WebAuthn user handle is rejected", async () => {
      await expectError(
        () =>
          callFunction("verifyPasskeyAuthentication", userA.token, {
            challengeId: "unused-challenge",
            response: makeAuthenticationResponse({
              userHandle: {
                unexpected: "object",
              },
            }),
          }),
        "INVALID_ARGUMENT",
      );
    });
  });

  // ===========================================================================
  // GROUP D - Input validation and resource limits
  // ===========================================================================

  await t.test("GROUP D - Input validation and resource limits", async (t) => {
    await t.test("Null registration payload is rejected", async () => {
      await expectError(
        () => callFunction("verifyPasskeyRegistration", userA.token, null),
        "INVALID_ARGUMENT",
      );
    });

    await t.test("Array registration payload is rejected", async () => {
      await expectError(
        () => callFunction("verifyPasskeyRegistration", userA.token, []),
        "INVALID_ARGUMENT",
      );
    });

    await t.test("Null authentication payload is rejected", async () => {
      await expectError(
        () => callFunction("verifyPasskeyAuthentication", userA.token, null),
        "INVALID_ARGUMENT",
      );
    });

    await t.test("Array authentication payload is rejected", async () => {
      await expectError(
        () => callFunction("verifyPasskeyAuthentication", userA.token, []),
        "INVALID_ARGUMENT",
      );
    });

    await t.test(
      "Maximum callable payload size is enforced by every function",
      async () => {
        // This payload is larger than the server-side 512 KiB limit.
        // Each function must reject it before executing its main logic.
        const oversizedData = {
          padding: "A".repeat(MAX_CALLABLE_PAYLOAD_BYTES + 128),
        };

        for (const name of FUNCTION_NAMES) {
          await expectError(
            () => callFunction(name, userA.token, oversizedData),
            "INVALID_ARGUMENT",
          );
        }
      },
    );

    await t.test("Nine authenticator transports are rejected", async () => {
      await expectError(
        () =>
          callFunction("verifyPasskeyRegistration", userA.token, {
            challengeId: `transport-limit-${crypto.randomUUID()}`,
            response: makeRegistrationResponse({
              transports: Array(MAX_AUTHENTICATOR_TRANSPORTS + 1).fill(
                "internal",
              ),
            }),
          }),
        "INVALID_ARGUMENT",
      );
    });

    await t.test(
      "Eight authenticator transports pass the size validation",
      async () => {
        // The challenge does not exist. Reaching NOT_FOUND proves that
        // eight transports passed the transport limit validation.
        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId: `transport-boundary-${crypto.randomUUID()}`,
              response: makeRegistrationResponse({
                transports: Array(MAX_AUTHENTICATOR_TRANSPORTS).fill(
                  "internal",
                ),
              }),
            }),
          "NOT_FOUND",
        );
      },
    );

    await t.test(
      "Non-array authenticator transports are rejected",
      async () => {
        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId: "invalid-transports",
              response: makeRegistrationResponse({
                transports: "internal",
              }),
            }),
          "INVALID_ARGUMENT",
        );
      },
    );

    await t.test(
      "Non-string authenticator transports are rejected",
      async () => {
        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId: "invalid-transport-type",
              response: makeRegistrationResponse({
                transports: ["internal", 123],
              }),
            }),
          "INVALID_ARGUMENT",
        );
      },
    );

    await t.test(
      "Overlong authenticator transport identifiers are rejected",
      async () => {
        await expectError(
          () =>
            callFunction("verifyPasskeyRegistration", userA.token, {
              challengeId: "overlong-transport",
              response: makeRegistrationResponse({
                transports: ["A".repeat(33)],
              }),
            }),
          "INVALID_ARGUMENT",
        );
      },
    );
  });
});
