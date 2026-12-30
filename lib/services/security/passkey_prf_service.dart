
import 'dart:convert';

import 'package:passkeys/authenticator.dart';
import 'package:passkeys/types.dart';

/// Contains the result of a passkey registration.
///
/// The relying party response contains public WebAuthn data only.
class PasskeyPrfRegistrationResult {
  const PasskeyPrfRegistrationResult({
    required this.credentialId,
    required this.relyingPartyResponse,
  });

  final String credentialId;
  final Map<String, dynamic> relyingPartyResponse;
}

/// Contains the result of a passkey authentication.
///
/// The PRF output must remain on the client and must never be serialized
/// or sent to the relying party server.
class PasskeyPrfAuthenticationResult {
  PasskeyPrfAuthenticationResult({
    required this.credentialId,
    required List<int> prfOutput,
    required this.relyingPartyResponse,
  }) : prfOutput = List.unmodifiable(prfOutput);

  final String credentialId;
  final List<int> prfOutput;
  final Map<String, dynamic> relyingPartyResponse;
}

/// Thrown when the selected passkey does not support the PRF extension.
class PasskeyPrfUnavailableException implements Exception {
  const PasskeyPrfUnavailableException(this.credentialId);

  final String credentialId;

  @override
  String toString() {
    return 'The selected passkey does not support WebAuthn PRF.';
  }
}

/// Handles WebAuthn passkey operations that require the PRF extension.
///
/// This service only handles the client-side ceremonies.
/// The relying party server must independently verify every response.
class PasskeyPrfService {
  PasskeyPrfService({
    PasskeyAuthenticatorInterface? authenticator,
    bool debugMode = false,
  }) : _authenticator =
            authenticator ?? PasskeyAuthenticator(debugMode: debugMode);

  static const int prfSaltLength = 32;
  static const int prfOutputLength = 32;

  final PasskeyAuthenticatorInterface _authenticator;

  /// Registers a passkey with the PRF extension enabled.
  ///
  /// [creationOptions] must contain valid WebAuthn registration options
  /// obtained from the relying party server.
  ///
  /// [prfSalt] must be the same salt later used during authentication.
  Future<PasskeyPrfRegistrationResult> register({
    required Map<String, dynamic> creationOptions,
    required List<int> prfSalt,
  }) async {
    _validatePrfSalt(prfSalt);

    final parsedRequest = RegisterRequestType.fromJson(
      Map<String, dynamic>.from(creationOptions),
    );

    // Explicitly set PRF through the typed constructor.
    // This avoids relying on fromJson to preserve the PRF parameter.
    final request = RegisterRequestType(
      challenge: parsedRequest.challenge,
      relyingParty: parsedRequest.relyingParty,
      user: parsedRequest.user,
      excludeCredentials: parsedRequest.excludeCredentials,
      authSelectionType: parsedRequest.authSelectionType,
      pubKeyCredParams: parsedRequest.pubKeyCredParams,
      timeout: parsedRequest.timeout,
      attestation: parsedRequest.attestation,
      prf: _encodePrfSalt(prfSalt),
    );

    final response = await _authenticator.register(request);

    if (response.id.isEmpty) {
      throw const FormatException(
        'The authenticator returned an empty credential ID.',
      );
    }

    final prfExtension = response.clientExtensionResults?['prf'];

    final prfEnabled =
        prfExtension is Map && prfExtension['enabled'] == true;

    if (!prfEnabled) {
      throw PasskeyPrfUnavailableException(response.id);
    }

    return PasskeyPrfRegistrationResult(
      credentialId: response.id,
      relyingPartyResponse: _buildRegistrationResponse(response),
    );
  }

  /// Authenticates with a passkey and retrieves its PRF output.
  ///
  /// [requestOptions] must contain valid WebAuthn authentication options
  /// obtained from the relying party server.
  ///
  /// [prfSalt] must be exactly the salt used during registration.
  Future<PasskeyPrfAuthenticationResult> authenticate({
    required Map<String, dynamic> requestOptions,
    required List<int> prfSalt,
  }) async {
    _validatePrfSalt(prfSalt);

    final parsedRequest = AuthenticateRequestType.fromJson(
      Map<String, dynamic>.from(requestOptions),
      mediation: MediationType.Optional,
      preferImmediatelyAvailableCredentials: false,
    );

    // Explicitly set PRF through the typed constructor.
    // Preserve all relevant options parsed from the server response.
    final request = AuthenticateRequestType(
      relyingPartyId: parsedRequest.relyingPartyId,
      challenge: parsedRequest.challenge,
      mediation: parsedRequest.mediation,
      preferImmediatelyAvailableCredentials:
          parsedRequest.preferImmediatelyAvailableCredentials,
      timeout: parsedRequest.timeout,
      userVerification: parsedRequest.userVerification,
      allowCredentials: parsedRequest.allowCredentials,
      prf: _encodePrfSalt(prfSalt),
      canBeSecurityKey: parsedRequest.canBeSecurityKey,
    );

    final response = await _authenticator.authenticate(request);

    if (response.id.isEmpty) {
      throw const FormatException(
        'The authenticator returned an empty credential ID.',
      );
    }

    final prfOutput = _extractPrfOutput(
      response.clientExtensionResults,
    );

    return PasskeyPrfAuthenticationResult(
      credentialId: response.id,
      prfOutput: prfOutput,
      relyingPartyResponse: _buildAuthenticationResponse(response),
    );
  }

  /// Encodes the PRF salt using unpadded Base64URL.
  String _encodePrfSalt(List<int> salt) {
    return base64Url.encode(salt).replaceAll('=', '');
  }

  /// Extracts and validates the first PRF result.
  List<int> _extractPrfOutput(
    Map<String?, Object?>? clientExtensionResults,
  ) {
    final prfExtension = clientExtensionResults?['prf'];

    if (prfExtension is! Map) {
      throw const FormatException(
        'The authenticator did not return PRF results.',
      );
    }

    final results = prfExtension['results'];

    if (results is! Map) {
      throw const FormatException(
        'The authenticator returned invalid PRF results.',
      );
    }

    final encodedOutput = results['first'];

    if (encodedOutput is! String || encodedOutput.isEmpty) {
      throw const FormatException(
        'The authenticator did not return the first PRF result.',
      );
    }

    final decodedOutput = base64Url.decode(
      base64Url.normalize(encodedOutput),
    );

    if (decodedOutput.length != prfOutputLength) {
      throw const FormatException(
        'The PRF output must contain exactly 32 bytes.',
      );
    }

    return decodedOutput;
  }

  /// Builds a registration response without forwarding unexpected
  /// extension outputs.
  Map<String, dynamic> _buildRegistrationResponse(
    RegisterResponseType response,
  ) {
    return Map.unmodifiable({
      'id': response.id,
      'rawId': response.rawId,
      'type': 'public-key',
      'response': Map<String, dynamic>.unmodifiable({
        'clientDataJSON': response.clientDataJSON,
        'attestationObject': response.attestationObject,
        'transports': List<String>.unmodifiable(
          response.transports.whereType<String>(),
        ),
      }),
      'clientExtensionResults': const {
        'prf': {
          'enabled': true,
        },
      },
    });
  }

  /// Builds an authentication response without forwarding the PRF output.
  Map<String, dynamic> _buildAuthenticationResponse(
    AuthenticateResponseType response,
  ) {
    return Map.unmodifiable({
      'id': response.id,
      'rawId': response.rawId,
      'type': 'public-key',
      'response': Map<String, dynamic>.unmodifiable({
        'clientDataJSON': response.clientDataJSON,
        'authenticatorData': response.authenticatorData,
        'signature': response.signature,
        'userHandle':
            response.userHandle.isEmpty ? null : response.userHandle,
      }),
      'clientExtensionResults': const <String, dynamic>{},
    });
  }

  void _validatePrfSalt(List<int> salt) {
    if (salt.length != prfSaltLength ||
        salt.any((byte) => byte < 0 || byte > 255)) {
      throw const FormatException(
        'The PRF salt must contain exactly 32 valid bytes.',
      );
    }
  }
}
