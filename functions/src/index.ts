
import {createHash} from "node:crypto";

import {getApps, initializeApp} from "firebase-admin/app";
import {FieldValue, getFirestore, Timestamp} from "firebase-admin/firestore";

import {
  generateAuthenticationOptions,
  generateRegistrationOptions,
  verifyAuthenticationResponse,
  verifyRegistrationResponse,
  type AuthenticationResponseJSON,
  type AuthenticatorTransport,
  type RegistrationResponseJSON,
  type WebAuthnCredential,
} from "@simplewebauthn/server";

import {setGlobalOptions} from "firebase-functions";
import {defineString} from "firebase-functions/params";
import {HttpsError, onCall} from "firebase-functions/v2/https";

// App Check is enforced in production but disabled in the local emulator.
// This allows security tests to exercise the function handlers directly.
const callableOptions = {
  enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== "true",
};

// Initialize Firebase Admin once.
if (getApps().length === 0) {
  initializeApp();
}

const db = getFirestore();

const webAuthnRpId = defineString("WEBAUTHN_RP_ID");
const webAuthnOrigin = defineString("WEBAUTHN_ORIGIN");

const challengeLifetimeMs = 5 * 60 * 1000;

const maxCallablePayloadBytes = 512 * 1024;
const maxAuthenticatorTransports = 8;

setGlobalOptions({
  maxInstances: 10,
});

/**
 * Checks whether a value is a non-array object.
 *
 * @param {unknown} value The value to test.
 * @return {boolean} True if the value is a valid record.
 */
function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * Rejects callable requests whose serialized data exceeds the size limit.
 *
 * @param {unknown} data The request payload.
 * @throws {HttpsError} If the payload is invalid or too large.
 */
function validateCallablePayload(data: unknown): void {
  let serializedData: string;

  try {
    serializedData = JSON.stringify(data) ?? "";
  } catch {
    throw new HttpsError("invalid-argument", "Invalid request payload.");
  }

  if (Buffer.byteLength(serializedData, "utf8") > maxCallablePayloadBytes) {
    throw new HttpsError(
      "invalid-argument",
      "Request payload is too large.",
    );
  }
}

/**
 * Validates the authenticator transports included in a registration response.
 *
 * The function receives the raw registration response, not the complete
 * callable request.
 *
 * @param {unknown} response The raw registration response.
 * @throws {HttpsError} If the transports field is invalid.
 */
function validateRegistrationTransports(response: unknown): void {
  if (!isRecord(response)) {
    throw new HttpsError(
      "invalid-argument",
      "Invalid registration response.",
    );
  }

  const transports = response.transports;

  // Transports are optional in the WebAuthn response.
  if (transports === undefined) {
    return;
  }

  if (
    !Array.isArray(transports) ||
    transports.length > maxAuthenticatorTransports
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Invalid authenticator transports.",
    );
  }

  if (
    transports.some(
      (transport) =>
        typeof transport !== "string" || transport.length > 32,
    )
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Invalid authenticator transports.",
    );
  }
}

/**
 * Returns the trusted WebAuthn configuration.
 *
 * The origin is configured on the server and is never
 * accepted from the client.
 *
 * @return {object} Trusted WebAuthn configuration.
 * @throws {HttpsError} If the configuration is invalid.
 */
function getWebAuthnConfiguration(): {
  rpId: string;
  origin: string;
  } {
  const rpId = webAuthnRpId.value().trim().toLowerCase();
  const origin = webAuthnOrigin.value().trim();

  const validLabel = /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/;

  const validRpId =
    rpId === "localhost" ||
    (rpId.includes(".") &&
      rpId.split(".").every((label) => validLabel.test(label)));

  if (!validRpId) {
    throw new HttpsError(
      "failed-precondition",
      "La configurazione RP ID non è valida.",
    );
  }

  let parsedOrigin: URL;

  try {
    parsedOrigin = new URL(origin);
  } catch {
    throw new HttpsError(
      "failed-precondition",
      "La configurazione Origin non è valida.",
    );
  }

  if (
    parsedOrigin.protocol !== "https:" ||
    parsedOrigin.origin !== origin ||
    parsedOrigin.hostname !== rpId
  ) {
    throw new HttpsError(
      "failed-precondition",
      "La configurazione Origin non corrisponde al RP ID.",
    );
  }

  return {rpId, origin};
}

/**
 * Returns only supported authenticator transport identifiers.
 *
 * @param {unknown} value The stored transport identifiers.
 * @return {AuthenticatorTransport[]} Supported transports.
 */
function getSupportedTransports(value: unknown): AuthenticatorTransport[] {
  const supportedTransports = new Set([
    "ble",
    "cable",
    "hybrid",
    "internal",
    "nfc",
    "smart-card",
    "usb",
  ]);

  if (!Array.isArray(value)) {
    return [];
  }

  return value.filter(
    (transport): transport is AuthenticatorTransport =>
      typeof transport === "string" && supportedTransports.has(transport),
  );
}

/**
 * Generates registration options for an authenticated user.
 */
export const beginPasskeyRegistration = onCall(
  callableOptions,
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Devi effettuare l'accesso.");
    }

    validateCallablePayload(request.data);

    const uid = request.auth.uid;
    const {rpId} = getWebAuthnConfiguration();

    // Use a stable, pseudonymous WebAuthn user identifier.
    const userId = createHash("sha256")
      .update(`relit-webauthn-user:${uid}`)
      .digest();

    const webAuthnUserId = userId.toString("base64url");
    const userName = `relit-${userId.toString("hex").slice(0, 24)}`;

    // Generate a separate Firestore document for each attempt.
    const challengeRef = db
      .collection("users")
      .doc(uid)
      .collection("webauthnChallenges")
      .doc();

    const options = await generateRegistrationOptions({
      rpName: "Relit",
      rpID: rpId,
      userID: userId,
      userName,
      timeout: challengeLifetimeMs,
      attestationType: "none",
      authenticatorSelection: {
        residentKey: "required",
        userVerification: "required",
      },
    });

    await challengeRef.set({
      challenge: options.challenge,
      webAuthnUserId,
      rpId,
      createdAt: FieldValue.serverTimestamp(),
      expiresAt: Timestamp.fromMillis(Date.now() + challengeLifetimeMs),
    });

    // The challenge ID identifies this exact registration attempt.
    return {
      challengeId: challengeRef.id,
      options,
    };
  },
);

/**
 * Verifies a passkey registration and stores its public credential.
 */
export const verifyPasskeyRegistration = onCall(
  callableOptions,
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Devi effettuare l'accesso.");
    }

    validateCallablePayload(request.data);

    const uid = request.auth.uid;
    const {rpId, origin} = getWebAuthnConfiguration();

    // Validate the request envelope.
    if (!isRecord(request.data)) {
      throw new HttpsError("invalid-argument", "Richiesta non valida.");
    }

    const challengeId = request.data.challengeId;
    const rawResponse = request.data.response;

    if (
      typeof challengeId !== "string" ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(challengeId) ||
      !isRecord(rawResponse)
    ) {
      throw new HttpsError(
        "invalid-argument",
        "Dati di registrazione non validi.",
      );
    }

    // Enforce limits before accessing Firestore.
    validateRegistrationTransports(rawResponse);

    // Retrieve the challenge belonging to the authenticated user.
    const challengeRef = db
      .collection("users")
      .doc(uid)
      .collection("webauthnChallenges")
      .doc(challengeId);

    const challengeSnapshot = await challengeRef.get();

    if (!challengeSnapshot.exists) {
      throw new HttpsError(
        "not-found",
        "Challenge non trovata o già utilizzata.",
      );
    }

    const challengeData = challengeSnapshot.data();
    const expiresAt = challengeData?.expiresAt;

    if (
      typeof challengeData?.challenge !== "string" ||
      typeof challengeData.webAuthnUserId !== "string" ||
      challengeData.rpId !== rpId ||
      !(expiresAt instanceof Timestamp) ||
      expiresAt.toMillis() <= Date.now()
    ) {
      throw new HttpsError(
        "deadline-exceeded",
        "La challenge è scaduta o non è valida.",
      );
    }

    // Validate the minimum data required for verification.
    // Validate the registration response returned by Flutter passkeys.
    if (
      typeof rawResponse.id !== "string" ||
      typeof rawResponse.rawId !== "string" ||
      rawResponse.rawId !== rawResponse.id ||
      typeof rawResponse.clientDataJSON !== "string" ||
      typeof rawResponse.attestationObject !== "string" ||
      (
        rawResponse.transports !== undefined &&
        !Array.isArray(rawResponse.transports)
      )
    ) {
      throw new HttpsError(
        "invalid-argument",
        "Risposta dell'autenticatore non valida.",
      );
    }

    // PRF results must never be transmitted to the backend.
    if (
      rawResponse.clientExtensionResults !== undefined &&
      rawResponse.clientExtensionResults !== null
    ) {
      throw new HttpsError(
        "invalid-argument",
        "I risultati delle estensioni non devono essere inviati al server.",
      );
    }

    // Convert the Flutter response into SimpleWebAuthn's expected format.
    const registrationResponse = {
      id: rawResponse.id,
      rawId: rawResponse.rawId,
      type: "public-key" as const,
      response: {
        attestationObject: rawResponse.attestationObject,
        clientDataJSON: rawResponse.clientDataJSON,
        transports: getSupportedTransports(rawResponse.transports),
      },
    } as RegistrationResponseJSON;

    // Verify the cryptographic registration response.
    let verification: Awaited<
      ReturnType<typeof verifyRegistrationResponse>
    >;

    try {
      verification = await verifyRegistrationResponse({
        response: registrationResponse,
        expectedChallenge: challengeData.challenge,
        expectedOrigin: origin,
        expectedRPID: rpId,
        requireUserVerification: true,
      });
    } catch {
      throw new HttpsError(
        "permission-denied",
        "Verifica della registrazione WebAuthn non riuscita.",
      );
    }

    if (!verification.verified || !verification.registrationInfo) {
      throw new HttpsError(
        "permission-denied",
        "La registrazione della passkey non è stata verificata.",
      );
    }

    const registrationInfo = verification.registrationInfo;
    const credential = registrationInfo.credential;

    // Hash the credential ID to obtain a safe Firestore document ID.
    const credentialDocumentId = createHash("sha256")
      .update(credential.id)
      .digest("hex");

    const credentialRef = db
      .collection("webauthnCredentials")
      .doc(credentialDocumentId);

    // Consume the challenge and save the credential atomically.
    const saved = await db.runTransaction(async (transaction) => {
      const latestChallenge = await transaction.get(challengeRef);
      const existingCredential = await transaction.get(credentialRef);

      if (!latestChallenge.exists) {
        throw new HttpsError(
          "failed-precondition",
          "La challenge è già stata utilizzata.",
        );
      }

      const latestData = latestChallenge.data();
      const latestExpiry = latestData?.expiresAt;

      if (
        latestData?.challenge !== challengeData.challenge ||
        latestData?.webAuthnUserId !== challengeData.webAuthnUserId ||
        latestData?.rpId !== rpId ||
        !(latestExpiry instanceof Timestamp) ||
        latestExpiry.toMillis() <= Date.now()
      ) {
        throw new HttpsError(
          "deadline-exceeded",
          "La challenge è scaduta o non è più valida.",
        );
      }

      if (existingCredential.exists) {
        // Prevent reuse of an already registered credential.
        transaction.delete(challengeRef);
        return false;
      }

      transaction.create(credentialRef, {
        uid,
        credentialId: credential.id,
        publicKey: Buffer.from(credential.publicKey).toString("base64url"),
        counter: credential.counter,
        transports: credential.transports ?? [],
        deviceType: registrationInfo.credentialDeviceType,
        backedUp: registrationInfo.credentialBackedUp,
        webAuthnUserId: challengeData.webAuthnUserId,
        rpId,
        origin,
        createdAt: FieldValue.serverTimestamp(),
      });

      transaction.delete(challengeRef);

      return true;
    });

    if (!saved) {
      throw new HttpsError(
        "already-exists",
        "Questa passkey risulta già registrata.",
      );
    }

    return {
      verified: true,
    };
  },
);

/**
 * Generates authentication options for one registered passkey.
 *
 * The credential ID is selected by the client from its keyring.
 * The server verifies that the credential belongs to the authenticated user.
 */
export const beginPasskeyAuthentication = onCall(
  callableOptions,
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Devi effettuare l'accesso.");
    }

    validateCallablePayload(request.data);

    if (!isRecord(request.data)) {
      throw new HttpsError("invalid-argument", "Richiesta non valida.");
    }

    const credentialId = request.data.credentialId;

    if (
      typeof credentialId !== "string" ||
      !/^[A-Za-z0-9_-]{1,2048}$/.test(credentialId)
    ) {
      throw new HttpsError(
        "invalid-argument",
        "Identificativo della passkey non valido.",
      );
    }

    const uid = request.auth.uid;
    const {rpId} = getWebAuthnConfiguration();

    // Derive the credential document ID without exposing the raw ID in paths.
    const credentialDocumentId = createHash("sha256")
      .update(credentialId)
      .digest("hex");

    const credentialRef = db
      .collection("webauthnCredentials")
      .doc(credentialDocumentId);

    const credentialSnapshot = await credentialRef.get();

    if (!credentialSnapshot.exists) {
      throw new HttpsError("not-found", "Passkey non trovata.");
    }

    const credentialData = credentialSnapshot.data();

    // A user cannot authenticate with another user's credential.
    if (
      !credentialData ||
      credentialData.uid !== uid ||
      credentialData.credentialId !== credentialId ||
      credentialData.rpId !== rpId ||
      typeof credentialData.publicKey !== "string" ||
      !Number.isSafeInteger(credentialData.counter) ||
      credentialData.counter < 0
    ) {
      throw new HttpsError("not-found", "Passkey non trovata.");
    }

    const transports = getSupportedTransports(credentialData.transports);

    // Each authentication attempt gets its own challenge document.
    const challengeRef = db
      .collection("users")
      .doc(uid)
      .collection("webauthnChallenges")
      .doc();

    const options = await generateAuthenticationOptions({
      rpID: rpId,
      allowCredentials: [
        {
          id: credentialData.credentialId,
          transports,
        },
      ],
      timeout: challengeLifetimeMs,
      userVerification: "required",
    });

    await challengeRef.set({
      challenge: options.challenge,
      credentialDocumentId,
      rpId,
      createdAt: FieldValue.serverTimestamp(),
      expiresAt: Timestamp.fromMillis(Date.now() + challengeLifetimeMs),
    });

    return {
      challengeId: challengeRef.id,
      options,
    };
  },
);

/**
 * Verifies an authentication response and updates the credential counter.
 */
export const verifyPasskeyAuthentication = onCall(
  callableOptions,
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Devi effettuare l'accesso.");
    }

    validateCallablePayload(request.data);

    const uid = request.auth.uid;
    const {rpId, origin} = getWebAuthnConfiguration();

    if (!isRecord(request.data)) {
      throw new HttpsError("invalid-argument", "Richiesta non valida.");
    }

    const challengeId = request.data.challengeId;
    const rawResponse = request.data.response;

    if (
      typeof challengeId !== "string" ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(challengeId) ||
      !isRecord(rawResponse)
    ) {
      throw new HttpsError(
        "invalid-argument",
        "Dati di autenticazione non validi.",
      );
    }

    // Reject extension results because they may contain the PRF output.
    if (
      rawResponse.clientExtensionResults !== undefined &&
      rawResponse.clientExtensionResults !== null
    ) {
      throw new HttpsError(
        "invalid-argument",
        "I risultati delle estensioni non devono essere inviati al server.",
      );
    }

    const {
      id,
      rawId,
      clientDataJSON,
      authenticatorData,
      signature,
      userHandle,
    } = rawResponse;

    if (
      typeof id !== "string" ||
      typeof rawId !== "string" ||
      id !== rawId ||
      !/^[A-Za-z0-9_-]{1,2048}$/.test(rawId) ||
      typeof clientDataJSON !== "string" ||
      typeof authenticatorData !== "string" ||
      typeof signature !== "string" ||
      (userHandle !== null && typeof userHandle !== "string")
    ) {
      throw new HttpsError(
        "invalid-argument",
        "Risposta dell'autenticatore non valida.",
      );
    }

    const normalizedUserHandle =
      typeof userHandle === "string" && userHandle.length > 0 ?
        userHandle :
        null;

    const credentialDocumentId = createHash("sha256")
      .update(rawId)
      .digest("hex");

    const challengeRef = db
      .collection("users")
      .doc(uid)
      .collection("webauthnChallenges")
      .doc(challengeId);

    const credentialRef = db
      .collection("webauthnCredentials")
      .doc(credentialDocumentId);

    const challengeSnapshot = await challengeRef.get();

    if (!challengeSnapshot.exists) {
      throw new HttpsError(
        "not-found",
        "Challenge non trovata o già utilizzata.",
      );
    }

    const challengeData = challengeSnapshot.data();
    const expiresAt = challengeData?.expiresAt;

    if (
      typeof challengeData?.challenge !== "string" ||
      challengeData.rpId !== rpId ||
      challengeData.credentialDocumentId !== credentialDocumentId ||
      !(expiresAt instanceof Timestamp) ||
      expiresAt.toMillis() <= Date.now()
    ) {
      throw new HttpsError(
        "deadline-exceeded",
        "La challenge è scaduta o non è valida.",
      );
    }

    const credentialSnapshot = await credentialRef.get();

    if (!credentialSnapshot.exists) {
      throw new HttpsError("not-found", "Passkey non trovata.");
    }

    const credentialData = credentialSnapshot.data();

    if (
      !credentialData ||
      credentialData.uid !== uid ||
      credentialData.credentialId !== rawId ||
      credentialData.rpId !== rpId ||
      typeof credentialData.publicKey !== "string" ||
      typeof credentialData.webAuthnUserId !== "string" ||
      !Number.isSafeInteger(credentialData.counter) ||
      credentialData.counter < 0
    ) {
      throw new HttpsError(
        "permission-denied",
        "La passkey non appartiene all'utente autenticato.",
      );
    }

    // Validate the optional WebAuthn user handle when supplied.
    if (
      normalizedUserHandle !== null &&
      normalizedUserHandle !== credentialData.webAuthnUserId
    ) {
      throw new HttpsError(
        "permission-denied",
        "Identificativo utente WebAuthn non valido.",
      );
    }

    const publicKey = new Uint8Array(
      Buffer.from(credentialData.publicKey, "base64url"),
    );

    if (publicKey.length === 0) {
      throw new HttpsError(
        "failed-precondition",
        "Chiave pubblica della passkey non valida.",
      );
    }

    const credential: WebAuthnCredential = {
      id: credentialData.credentialId,
      publicKey,
      counter: credentialData.counter,
      transports: getSupportedTransports(credentialData.transports),
    };

    // Reconstruct only the standard assertion fields.
    // PRF extension results remain on the client.
    const authenticationResponse = {
      id,
      rawId,
      type: "public-key" as const,
      response: {
        clientDataJSON,
        authenticatorData,
        signature,
        userHandle: normalizedUserHandle,
      },
    } as AuthenticationResponseJSON;

    let verification: Awaited<
      ReturnType<typeof verifyAuthenticationResponse>
    >;

    try {
      verification = await verifyAuthenticationResponse({
        response: authenticationResponse,
        expectedChallenge: challengeData.challenge,
        expectedOrigin: origin,
        expectedRPID: rpId,
        credential,
        requireUserVerification: true,
      });
    } catch {
      throw new HttpsError(
        "permission-denied",
        "Verifica dell'autenticazione WebAuthn non riuscita.",
      );
    }

    const authenticationInfo = verification.authenticationInfo;

    if (
      !verification.verified ||
      !authenticationInfo.userVerified ||
      authenticationInfo.credentialID !== credential.id ||
      authenticationInfo.origin !== origin ||
      authenticationInfo.rpID !== rpId
    ) {
      throw new HttpsError(
        "permission-denied",
        "Autenticazione WebAuthn non verificata.",
      );
    }

    const newCounter = authenticationInfo.newCounter;

    if (!Number.isSafeInteger(newCounter) || newCounter < 0) {
      throw new HttpsError(
        "failed-precondition",
        "Contatore della passkey non valido.",
      );
    }

    // Consume the challenge and update the counter atomically.
    await db.runTransaction(async (transaction) => {
      const latestChallenge = await transaction.get(challengeRef);
      const latestCredential = await transaction.get(credentialRef);

      if (!latestChallenge.exists || !latestCredential.exists) {
        throw new HttpsError(
          "failed-precondition",
          "La challenge o la passkey non sono più disponibili.",
        );
      }

      const latestChallengeData = latestChallenge.data();
      const latestExpiresAt = latestChallengeData?.expiresAt;
      const latestCredentialData = latestCredential.data();

      if (
        latestChallengeData?.challenge !== challengeData.challenge ||
        latestChallengeData?.rpId !== rpId ||
        latestChallengeData?.credentialDocumentId !== credentialDocumentId ||
        !(latestExpiresAt instanceof Timestamp) ||
        latestExpiresAt.toMillis() <= Date.now()
      ) {
        throw new HttpsError(
          "deadline-exceeded",
          "La challenge è scaduta o è già stata utilizzata.",
        );
      }

      if (
        !latestCredentialData ||
        latestCredentialData.uid !== uid ||
        latestCredentialData.credentialId !== rawId ||
        latestCredentialData.publicKey !== credentialData.publicKey ||
        latestCredentialData.counter !== credentialData.counter
      ) {
        throw new HttpsError(
          "failed-precondition",
          "La credenziale è stata modificata durante l'autenticazione.",
        );
      }

      transaction.update(credentialRef, {
        counter: newCounter,
        deviceType: authenticationInfo.credentialDeviceType,
        backedUp: authenticationInfo.credentialBackedUp,
        lastUsedAt: FieldValue.serverTimestamp(),
      });

      transaction.delete(challengeRef);
    });

    return {
      verified: true,
    };
  },
);
