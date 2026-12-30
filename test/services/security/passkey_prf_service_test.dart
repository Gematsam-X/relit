
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:passkeys/types.dart';
import 'package:relit/services/security/passkey_prf_service.dart';

void main() {
  late FakePasskeyAuthenticator authenticator;
  late PasskeyPrfService service;

  final prfSalt = List<int>.generate(32, (index) => index);
  final prfOutput = List<int>.generate(32, (index) => index + 1);

  String encodeBytes(List<int> bytes) {
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  setUp(() {
    authenticator = FakePasskeyAuthenticator();

    service = PasskeyPrfService(
      authenticator: authenticator,
    );
  });

  final registrationOptions = <String, dynamic>{
    'challenge': 'dGVzdC1jaGFsbGVuZ2U',
    'rp': {
      'name': 'Relit',
      'id': 'relit.example',
    },
    'user': {
      'id': 'dGVzdC11c2Vy',
      'name': 'test-user',
      'displayName': 'Test User',
    },
    'pubKeyCredParams': [
      {
        'type': 'public-key',
        'alg': -7,
      },
    ],
    'timeout': 60000,
    'attestation': 'none',
    'excludeCredentials': <Map<String, dynamic>>[],
  };

  final authenticationOptions = <String, dynamic>{
    'challenge': 'dGVzdC1jaGFsbGVuZ2U',
    'rpId': 'relit.example',
    'allowCredentials': <Map<String, dynamic>>[],
    'timeout': 60000,
    'userVerification': 'required',
  };

  group('Passkey registration', () {
    test('Registers a passkey with the PRF extension', () async {
      final result = await service.register(
        creationOptions: registrationOptions,
        prfSalt: prfSalt,
      );

      expect(result.credentialId, 'test-credential');

      // The exact salt must be passed to the WebAuthn registration request.
      expect(
        authenticator.lastRegistrationRequest?.prf,
        encodeBytes(prfSalt),
      );

      // Registration normally reports whether PRF is enabled.
      // It does not need to return the derived secret.
      expect(
        result.relyingPartyResponse['clientExtensionResults'],
        {
          'prf': {
            'enabled': true,
          },
        },
      );
    });

    test('Does not expose PRF output in registration response', () async {
      authenticator.registrationResponse = RegisterResponseType(
        id: 'test-credential',
        rawId: 'test-credential',
        clientDataJSON: 'client-data',
        attestationObject: 'attestation',
        transports: const ['internal'],
        clientExtensionResults: {
          'prf': {
            'enabled': true,
            'results': {
              'first': encodeBytes(prfOutput),
            },
          },
        },
      );

      final result = await service.register(
        creationOptions: registrationOptions,
        prfSalt: prfSalt,
      );

      expect(
        jsonEncode(result.relyingPartyResponse),
        isNot(contains(encodeBytes(prfOutput))),
      );
    });

    test('Rejects a credential without PRF support', () async {
      authenticator.registrationResponse = RegisterResponseType(
        id: 'test-credential',
        rawId: 'test-credential',
        clientDataJSON: 'client-data',
        attestationObject: 'attestation',
        transports: const ['internal'],
        clientExtensionResults: {
          'prf': {
            'enabled': false,
          },
        },
      );

      await expectLater(
        service.register(
          creationOptions: registrationOptions,
          prfSalt: prfSalt,
        ),
        throwsA(isA<PasskeyPrfUnavailableException>()),
      );
    });

    test('Rejects a missing PRF extension result', () async {
      authenticator.registrationResponse = RegisterResponseType(
        id: 'test-credential',
        rawId: 'test-credential',
        clientDataJSON: 'client-data',
        attestationObject: 'attestation',
        transports: const ['internal'],
      );

      await expectLater(
        service.register(
          creationOptions: registrationOptions,
          prfSalt: prfSalt,
        ),
        throwsA(isA<PasskeyPrfUnavailableException>()),
      );
    });

    test('Rejects an invalid PRF salt', () async {
      await expectLater(
        service.register(
          creationOptions: registrationOptions,
          prfSalt: List.filled(16, 1),
        ),
        throwsA(isA<FormatException>()),
      );

      expect(authenticator.lastRegistrationRequest, isNull);
    });
  });

  group('Passkey authentication', () {
    test('Extracts the 32-byte PRF output', () async {
      authenticator.authenticationResponse = AuthenticateResponseType(
        id: 'test-credential',
        rawId: 'test-credential',
        clientDataJSON: 'client-data',
        authenticatorData: 'authenticator-data',
        signature: 'signature',
        userHandle: 'test-user',
        clientExtensionResults: {
          'prf': {
            'results': {
              'first': encodeBytes(prfOutput),
            },
          },
        },
      );

      final result = await service.authenticate(
        requestOptions: authenticationOptions,
        prfSalt: prfSalt,
      );

      expect(result.credentialId, 'test-credential');
      expect(result.prfOutput, prfOutput);

      // Authentication must use the same salt associated with the credential.
      expect(
        authenticator.lastAuthenticationRequest?.prf,
        encodeBytes(prfSalt),
      );
    });

    test('Never includes PRF output in the server response', () async {
      final encodedOutput = encodeBytes(prfOutput);

      authenticator.authenticationResponse = AuthenticateResponseType(
        id: 'test-credential',
        rawId: 'test-credential',
        clientDataJSON: 'client-data',
        authenticatorData: 'authenticator-data',
        signature: 'signature',
        userHandle: 'test-user',
        clientExtensionResults: {
          'prf': {
            'results': {
              'first': encodedOutput,
            },
          },
        },
      );

      final result = await service.authenticate(
        requestOptions: authenticationOptions,
        prfSalt: prfSalt,
      );

      final serverJson = jsonEncode(result.relyingPartyResponse);

      expect(serverJson, isNot(contains(encodedOutput)));
      expect(serverJson, isNot(contains('results')));

      expect(
        result.relyingPartyResponse['clientExtensionResults'],
        isEmpty,
      );
    });

    test('Rejects a missing PRF result', () async {
      authenticator.authenticationResponse = AuthenticateResponseType(
        id: 'test-credential',
        rawId: 'test-credential',
        clientDataJSON: 'client-data',
        authenticatorData: 'authenticator-data',
        signature: 'signature',
        userHandle: 'test-user',
      );

      await expectLater(
        service.authenticate(
          requestOptions: authenticationOptions,
          prfSalt: prfSalt,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects a PRF output with an invalid length', () async {
      authenticator.authenticationResponse = AuthenticateResponseType(
        id: 'test-credential',
        rawId: 'test-credential',
        clientDataJSON: 'client-data',
        authenticatorData: 'authenticator-data',
        signature: 'signature',
        userHandle: 'test-user',
        clientExtensionResults: {
          'prf': {
            'results': {
              'first': encodeBytes(List.filled(16, 1)),
            },
          },
        },
      );

      await expectLater(
        service.authenticate(
          requestOptions: authenticationOptions,
          prfSalt: prfSalt,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects an invalid PRF salt', () async {
      await expectLater(
        service.authenticate(
          requestOptions: authenticationOptions,
          prfSalt: List.filled(16, 1),
        ),
        throwsA(isA<FormatException>()),
      );

      expect(authenticator.lastAuthenticationRequest, isNull);
    });
  });
}

class FakePasskeyAuthenticator implements PasskeyAuthenticatorInterface {
  RegisterResponseType registrationResponse = RegisterResponseType(
    id: 'test-credential',
    rawId: 'test-credential',
    clientDataJSON: 'client-data',
    attestationObject: 'attestation',
    transports: const ['internal'],
    clientExtensionResults: {
      'prf': {
        'enabled': true,
      },
    },
  );

  AuthenticateResponseType authenticationResponse =
      AuthenticateResponseType(
    id: 'test-credential',
    rawId: 'test-credential',
    clientDataJSON: 'client-data',
    authenticatorData: 'authenticator-data',
    signature: 'signature',
    userHandle: 'test-user',
    clientExtensionResults: {
      'prf': {
        'results': {
          'first': base64Url.encode(
            List<int>.generate(32, (index) => index + 1),
          ).replaceAll('=', ''),
        },
      },
    },
  );

  RegisterRequestType? lastRegistrationRequest;
  AuthenticateRequestType? lastAuthenticationRequest;

  @override
  Future<RegisterResponseType> register(
    RegisterRequestType request,
  ) async {
    lastRegistrationRequest = request;
    return registrationResponse;
  }

  @override
  Future<AuthenticateResponseType> authenticate(
    AuthenticateRequestType request,
  ) async {
    lastAuthenticationRequest = request;
    return authenticationResponse;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}
