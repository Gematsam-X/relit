"use strict";

const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const {before, after, test} = require("node:test");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore} = require("firebase-admin/firestore");

// Local-emulator-only configuration. Never point this suite at production.
const PROJECT_ID = "demo-relit-test";
const FUNCTIONS_URL = `http://127.0.0.1:5001/${PROJECT_ID}/us-central1`;
const AUTH_URL = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1";
const RP_ID = "relit-614f8.web.app";
const ORIGIN = `https://${RP_ID}`;

process.env.GCLOUD_PROJECT = PROJECT_ID;
process.env.FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080";

const adminApp = initializeApp(
  {projectId: PROJECT_ID},
  `security-group-e-${process.pid}`,
);
const db = getFirestore(adminApp);
const createdUsers = [];
const createdDocuments = new Map();
let userA;

function trackDocument(ref) {
  createdDocuments.set(ref.path, ref);
  return ref;
}

async function readJson(response) {
  const body = await response.text();
  if (!body) return {};
  try {
    return JSON.parse(body);
  } catch {
    return {rawResponse: body};
  }
}

async function createUser() {
  const email = `security-e-${crypto.randomUUID()}@example.test`;
  const response = await fetch(
    `${AUTH_URL}/accounts:signUp?key=fake-api-key`,
    {
      method: "POST",
      headers: {"Content-Type": "application/json"},
      body: JSON.stringify({
        email,
        password: "TestPassword123!",
        returnSecureToken: true,
      }),
      signal: AbortSignal.timeout(15000),
    },
  );
  const result = await readJson(response);
  assert.equal(response.ok, true, JSON.stringify(result));
  assert.equal(typeof result.localId, "string");
  assert.equal(typeof result.idToken, "string");
  const user = {uid: result.localId, token: result.idToken};
  createdUsers.push(user);
  return user;
}

async function callFunction(name, token, data) {
  const headers = {"Content-Type": "application/json"};
  if (token !== null) headers.Authorization = `Bearer ${token}`;
  const response = await fetch(`${FUNCTIONS_URL}/${name}`, {
    method: "POST",
    headers,
    body: JSON.stringify({data}),
    signal: AbortSignal.timeout(20000),
  });
  const body = await readJson(response);
  if (!response.ok || body.error) {
    const error = new Error(
      body.error?.message ?? body.rawResponse ?? `HTTP ${response.status}`,
    );
    error.code = body.error?.status ?? body.error?.code ??
      `HTTP_${response.status}`;
    throw error;
  }
  assert.ok(Object.hasOwn(body, "result"), JSON.stringify(body));
  return body.result;
}

async function expectError(operation, expectedCode) {
  await assert.rejects(operation(), (error) => {
    assert.equal(
      error.code,
      expectedCode,
      `Expected ${expectedCode}, received ${error.code}: ${error.message}`,
    );
    return true;
  });
}

// Minimal CBOR encoder for the test-only WebAuthn fmt:none attestation fixture.
function cborHeader(major, value) {
  assert.ok(Number.isSafeInteger(value) && value >= 0);
  const prefix = major << 5;
  if (value < 24) return Buffer.from([prefix | value]);
  if (value <= 0xff) return Buffer.from([prefix | 24, value]);
  if (value <= 0xffff) {
    const out = Buffer.alloc(3);
    out[0] = prefix | 25;
    out.writeUInt16BE(value, 1);
    return out;
  }
  if (value <= 0xffffffff) {
    const out = Buffer.alloc(5);
    out[0] = prefix | 26;
    out.writeUInt32BE(value, 1);
    return out;
  }
  throw new RangeError("CBOR fixture value too large");
}

function encodeCbor(value) {
  if (Buffer.isBuffer(value) || value instanceof Uint8Array) {
    const bytes = Buffer.from(value);
    return Buffer.concat([cborHeader(2, bytes.length), bytes]);
  }
  if (typeof value === "string") {
    const bytes = Buffer.from(value, "utf8");
    return Buffer.concat([cborHeader(3, bytes.length), bytes]);
  }
  if (typeof value === "number") {
    assert.ok(Number.isSafeInteger(value));
    return value >= 0 ? cborHeader(0, value) : cborHeader(1, -1 - value);
  }
  if (Array.isArray(value)) {
    return Buffer.concat([cborHeader(4, value.length), ...value.map(encodeCbor)]);
  }
  if (value instanceof Map) {
    const parts = [cborHeader(5, value.size)];
    for (const [key, item] of value) {
      parts.push(encodeCbor(key), encodeCbor(item));
    }
    return Buffer.concat(parts);
  }
  if (value === false) return Buffer.from([0xf4]);
  if (value === true) return Buffer.from([0xf5]);
  if (value === null) return Buffer.from([0xf6]);
  throw new TypeError(`Unsupported CBOR type: ${typeof value}`);
}

function makeClientDataJSON(type, challenge, origin) {
  return Buffer.from(JSON.stringify({
    type,
    challenge,
    origin,
    crossOrigin: false,
  }), "utf8").toString("base64url");
}

/**
 * Creates a valid fmt:none registration response carrying a real P-256 public
 * key. fmt:none has no attestation signature; the later assertion proves
 * possession of the matching private key.
 */
function makeRegistrationFixture(options, config = {}) {
  const origin = config.origin ?? ORIGIN;
  const rpId = config.rpId ?? RP_ID;
  const counter = config.counter ?? 10;
  assert.ok(Number.isInteger(counter) && counter >= 0 && counter <= 0xffffffff);

  const keyPair = crypto.generateKeyPairSync("ec", {
    namedCurve: "prime256v1",
  });
  const jwk = keyPair.publicKey.export({format: "jwk"});
  const credentialId = crypto.randomBytes(32).toString("base64url");
  const credentialIdBytes = Buffer.from(credentialId, "base64url");

  // COSE_Key: kty=EC2, alg=ES256, crv=P-256, with the public x/y coordinates.
  const cosePublicKey = encodeCbor(new Map([
    [1, 2],
    [3, -7],
    [-1, 1],
    [-2, Buffer.from(jwk.x, "base64url")],
    [-3, Buffer.from(jwk.y, "base64url")],
  ]));

  const rpIdHash = crypto.createHash("sha256").update(rpId).digest();
  const flags = Buffer.from([0x01 | 0x04 | 0x40]); // UP | UV | AT
  const counterBytes = Buffer.alloc(4);
  counterBytes.writeUInt32BE(counter);
  const aaguid = Buffer.alloc(16);
  const credentialIdLength = Buffer.alloc(2);
  credentialIdLength.writeUInt16BE(credentialIdBytes.length);
  const authenticatorData = Buffer.concat([
    rpIdHash,
    flags,
    counterBytes,
    aaguid,
    credentialIdLength,
    credentialIdBytes,
    cosePublicKey,
  ]);

  const attestationObject = encodeCbor(new Map([
    ["fmt", "none"],
    ["attStmt", new Map()],
    ["authData", authenticatorData],
  ]));

  return {
    credentialId,
    keyPair,
    userHandle: options.user.id,
    initialCounter: counter,
    response: {
      id: credentialId,
      rawId: credentialId,
      clientDataJSON: makeClientDataJSON(
        "webauthn.create",
        options.challenge,
        origin,
      ),
      attestationObject: attestationObject.toString("base64url"),
      transports: ["internal"],
    },
  };
}

/**
 * Creates an ES256 assertion over authenticatorData || SHA-256(clientDataJSON).
 * All values are test-owned; no personal passkey is used.
 */
function makeAuthenticationFixture(passkey, options, config = {}) {
  const origin = config.origin ?? ORIGIN;
  const rpId = config.rpId ?? RP_ID;
  const counter = config.counter ?? passkey.initialCounter + 1;
  const signingKey = config.signingKey ?? passkey.keyPair.privateKey;
  const challenge = config.challenge ?? options.challenge;
  assert.ok(Number.isInteger(counter) && counter >= 0 && counter <= 0xffffffff);

  const clientDataBytes = Buffer.from(JSON.stringify({
    type: "webauthn.get",
    challenge,
    origin,
    crossOrigin: false,
  }), "utf8");
  const authenticatorData = Buffer.concat([
    crypto.createHash("sha256").update(rpId).digest(),
    Buffer.from([0x01 | 0x04]), // UP | UV
    (() => {
      const out = Buffer.alloc(4);
      out.writeUInt32BE(counter);
      return out;
    })(),
  ]);
  const clientDataHash = crypto.createHash("sha256").update(clientDataBytes).digest();
  const signatureBase = Buffer.concat([authenticatorData, clientDataHash]);
  const signature = crypto.sign("sha256", signatureBase, signingKey);

  return {
    id: passkey.credentialId,
    rawId: passkey.credentialId,
    clientDataJSON: clientDataBytes.toString("base64url"),
    authenticatorData: authenticatorData.toString("base64url"),
    signature: signature.toString("base64url"),
    userHandle: passkey.userHandle,
  };
}

async function beginRegistration(user) {
  const result = await callFunction("beginPasskeyRegistration", user.token, {});
  assert.equal(typeof result.challengeId, "string");
  assert.equal(typeof result.options.challenge, "string");
  trackDocument(
    db.collection("users").doc(user.uid)
      .collection("webauthnChallenges").doc(result.challengeId),
  );
  return result;
}

async function registerTestPasskey(user, config = {}) {
  const start = await beginRegistration(user);
  const fixture = makeRegistrationFixture(start.options, config);
  const result = await callFunction("verifyPasskeyRegistration", user.token, {
    challengeId: start.challengeId,
    response: fixture.response,
  });
  assert.equal(result.verified, true);

  const credentialDocumentId = crypto
    .createHash("sha256")
    .update(fixture.credentialId)
    .digest("hex");
  const credentialRef = trackDocument(
    db.collection("webauthnCredentials").doc(credentialDocumentId),
  );
  assert.equal((await credentialRef.get()).exists, true);

  return {
    ...fixture,
    credentialDocumentId,
    credentialRef,
    userHandle: start.options.user.id,
    registrationChallengeId: start.challengeId,
  };
}

async function beginAuthentication(user, passkey) {
  const result = await callFunction(
    "beginPasskeyAuthentication",
    user.token,
    {credentialId: passkey.credentialId},
  );
  assert.equal(typeof result.challengeId, "string");
  assert.equal(typeof result.options.challenge, "string");
  trackDocument(
    db.collection("users").doc(user.uid)
      .collection("webauthnChallenges").doc(result.challengeId),
  );
  return result;
}

async function readChallenge(uid, challengeId) {
  return db.collection("users").doc(uid)
    .collection("webauthnChallenges").doc(challengeId).get();
}

before(async () => {
  userA = await createUser();
});

after(async () => {
  const cleanupErrors = [];
  for (const ref of createdDocuments.values()) {
    try {
      await ref.delete();
    } catch (error) {
      cleanupErrors.push(error);
    }
  }
  for (const user of createdUsers) {
    try {
      const response = await fetch(
        `${AUTH_URL}/accounts:delete?key=fake-api-key`,
        {
          method: "POST",
          headers: {"Content-Type": "application/json"},
          body: JSON.stringify({idToken: user.token}),
          signal: AbortSignal.timeout(15000),
        },
      );
      const body = await readJson(response);
      if (!response.ok) {
        cleanupErrors.push(new Error(JSON.stringify(body)));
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
  if (cleanupErrors.length) {
    throw new AggregateError(cleanupErrors, "Group E cleanup failed.");
  }
});

test("RELIT SECURITY GROUP E - Cryptographic WebAuthn tests", async (t) => {
  await t.test("Invalid authentication signature is rejected", async () => {
    const passkey = await registerTestPasskey(userA);
    const start = await beginAuthentication(userA, passkey);
    const attackerKey = crypto.generateKeyPairSync("ec", {
      namedCurve: "prime256v1",
    });
    const response = makeAuthenticationFixture(passkey, start.options, {
      signingKey: attackerKey.privateKey,
    });

    await expectError(
      () => callFunction("verifyPasskeyAuthentication", userA.token, {
        challengeId: start.challengeId,
        response,
      }),
      "PERMISSION_DENIED",
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, true);
    assert.equal((await passkey.credentialRef.get()).data().counter,
      passkey.initialCounter);
  });

  await t.test("Incorrect registration origin is rejected", async () => {
    const start = await beginRegistration(userA);
    const fixture = makeRegistrationFixture(start.options, {
      origin: "https://attacker.example",
    });

    await expectError(
      () => callFunction("verifyPasskeyRegistration", userA.token, {
        challengeId: start.challengeId,
        response: fixture.response,
      }),
      "PERMISSION_DENIED",
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, true);
  });

  await t.test("Incorrect registration RP ID is rejected", async () => {
    const start = await beginRegistration(userA);
    const fixture = makeRegistrationFixture(start.options, {
      rpId: "attacker.example",
    });

    await expectError(
      () => callFunction("verifyPasskeyRegistration", userA.token, {
        challengeId: start.challengeId,
        response: fixture.response,
      }),
      "PERMISSION_DENIED",
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, true);
  });

  await t.test("Incorrect authentication origin is rejected", async () => {
    const passkey = await registerTestPasskey(userA);
    const start = await beginAuthentication(userA, passkey);
    const response = makeAuthenticationFixture(passkey, start.options, {
      origin: "https://attacker.example",
    });

    await expectError(
      () => callFunction("verifyPasskeyAuthentication", userA.token, {
        challengeId: start.challengeId,
        response,
      }),
      "PERMISSION_DENIED",
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, true);
  });

  await t.test("Incorrect authentication RP ID is rejected", async () => {
    const passkey = await registerTestPasskey(userA);
    const start = await beginAuthentication(userA, passkey);
    const response = makeAuthenticationFixture(passkey, start.options, {
      rpId: "attacker.example",
    });

    await expectError(
      () => callFunction("verifyPasskeyAuthentication", userA.token, {
        challengeId: start.challengeId,
        response,
      }),
      "PERMISSION_DENIED",
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, true);
  });

  await t.test("Registration challenge cannot be replayed", async () => {
    const start = await beginRegistration(userA);
    const fixture = makeRegistrationFixture(start.options);
    const payload = {
      challengeId: start.challengeId,
      response: fixture.response,
    };

    const first = await callFunction(
      "verifyPasskeyRegistration", userA.token, payload,
    );
    assert.equal(first.verified, true);

    await expectError(
      () => callFunction("verifyPasskeyRegistration", userA.token, payload),
      "NOT_FOUND",
    );

    const credentialId = crypto.createHash("sha256")
      .update(fixture.credentialId).digest("hex");
    const credentialRef = trackDocument(
      db.collection("webauthnCredentials").doc(credentialId),
    );
    assert.equal((await credentialRef.get()).exists, true);
  });

  await t.test("Authentication challenge cannot be replayed", async () => {
    const passkey = await registerTestPasskey(userA);
    const start = await beginAuthentication(userA, passkey);
    const payload = {
      challengeId: start.challengeId,
      response: makeAuthenticationFixture(passkey, start.options),
    };

    const first = await callFunction(
      "verifyPasskeyAuthentication", userA.token, payload,
    );
    assert.equal(first.verified, true);

    await expectError(
      () => callFunction("verifyPasskeyAuthentication", userA.token, payload),
      "NOT_FOUND",
    );

    assert.equal(
      (await passkey.credentialRef.get()).data().counter,
      passkey.initialCounter + 1,
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, false);
  });

  await t.test("Concurrent challenge consumption permits exactly one success", async () => {
    const passkey = await registerTestPasskey(userA);
    const start = await beginAuthentication(userA, passkey);
    const payload = {
      challengeId: start.challengeId,
      response: makeAuthenticationFixture(passkey, start.options),
    };

    const results = await Promise.allSettled([
      callFunction("verifyPasskeyAuthentication", userA.token, payload),
      callFunction("verifyPasskeyAuthentication", userA.token, payload),
    ]);
    const successes = results.filter((item) => item.status === "fulfilled");
    const failures = results.filter((item) => item.status === "rejected");

    assert.equal(successes.length, 1, JSON.stringify(results.map((item) =>
      item.status === "rejected" ? item.reason.code : "SUCCESS")));
    assert.equal(failures.length, 1);
    assert.ok(
      ["NOT_FOUND", "FAILED_PRECONDITION", "INVALID_ARGUMENT"].includes(
        failures[0].reason.code,
      ),
      `Unexpected concurrency loser error: ${failures[0].reason.code}`,
    );
    assert.equal(
      (await passkey.credentialRef.get()).data().counter,
      passkey.initialCounter + 1,
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, false);
  });

  await t.test("Credential counter rollback is rejected", async () => {
    const passkey = await registerTestPasskey(userA, {counter: 10});
    const start = await beginAuthentication(userA, passkey);
    const response = makeAuthenticationFixture(passkey, start.options, {
      counter: passkey.initialCounter,
    });

    await expectError(
      () => callFunction("verifyPasskeyAuthentication", userA.token, {
        challengeId: start.challengeId,
        response,
      }),
      "PERMISSION_DENIED",
    );
    assert.equal(
      (await passkey.credentialRef.get()).data().counter,
      passkey.initialCounter,
    );
    assert.equal((await readChallenge(userA.uid, start.challengeId)).exists, true);
  });

  await t.test("External controls not yet testable locally", async (t) => {
    await t.test(
      "Rate limiting",
      {skip: "The current backend does not implement rate limiting yet."},
      () => {},
    );
    await t.test(
      "App Check enforcement",
      {skip: "App Check is disabled in this local emulator configuration; test on isolated staging."},
      () => {},
    );
    await t.test(
      "Invalid Firebase ID token signature",
      {skip: "The Functions Emulator is not a production-equivalent token-verification environment; test on isolated staging."},
      () => {},
    );
  });
});
