import 'dart:convert';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nw_pad/features/auth/data/http_auth_api.dart';
import 'package:nw_pad/features/auth/domain/auth_models.dart';
import '../../support/auth_fakes.dart' show testCredentialPolicy;

Map<String, Object?> loginResponse() => {
  'accessToken': 'access',
  'tokenType': 'Bearer',
  'expiresIn': 900,
  'username': 'operator',
};

Map<String, Object?> profileResponse() => {
  'username': 'operator',
  'display_name': 'Operator',
  'enabled': true,
  'status': 'ACTIVE',
  'must_change_password': false,
  'clientType': 'PAD',
  'role': 'PROCESS_MANAGER',
  'modules': [],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'resource and refresh failures preserve the account deactivation code',
    () async {
      final api = HttpAuthApi(
        baseUrl: 'https://backend.example',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'detail': 'Your account has been deactivated',
              'code': 'ACCOUNT_DEACTIVATED',
            }),
            401,
          ),
        ),
      );
      addTearDown(api.close);
      for (final request in <Future<Object?> Function()>[
        () => api.request(
          'access',
          'nfc/resolve',
          method: 'POST',
          body: {'uid': '04AB'},
        ),
        () => api.refresh('refresh'),
      ]) {
        await expectLater(
          request(),
          throwsA(
            isA<ApiFailure>()
                .having((e) => e.accountDeactivated, 'deactivation', isTrue)
                .having((e) => e.status, 'status', 401),
          ),
        );
      }
    },
  );

  test(
    'credential policy is discovered anonymously through the auth endpoint',
    () async {
      final api = HttpAuthApi(
        baseUrl: 'https://backend.example',
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/v1/auth/credential-policy');
          expect(request.headers['Authorization'], isNull);
          expect(request.body, isEmpty);
          return http.Response(
            jsonEncode(testCredentialPolicy(mode: 'PASSWORD', min: 8, max: 64)),
            200,
          );
        }),
      );
      addTearDown(api.close);
      final policy = await api.credentialPolicy();
      expect(policy.mode, 'PASSWORD');
      expect(policy.newCredential.minLength, 8);
      expect(policy.newCredential.maxLength, 64);
    },
  );

  test('profile reads module keys from the backend module records', () async {
    final api = HttpAuthApi(
      baseUrl: 'https://backend.example',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            ...profileResponse(),
            'role': 'STYLE_CONFIGURATOR',
            'modules': [
              {'key': 'tags', 'name': 'Tag Management', 'built_in': true},
              {'key': 'lots', 'name': 'Lots', 'built_in': true},
              {'key': 'tags', 'name': 'Duplicate key', 'built_in': true},
            ],
          }),
          200,
        ),
      ),
    );
    addTearDown(api.close);
    final profile = await api.profile('access');
    expect(profile.moduleKeys, {'tags', 'lots'});
    expect(profile.hasModule('tags'), isTrue);
    expect(profile.hasModule('storage'), isFalse);
    expect(() => profile.moduleKeys.add('storage'), throwsUnsupportedError);
  });

  test('missing modules are rejected and empty modules grant no access', () {
    for (final extra in <Map<String, Object?>>[
      {'modules': []},
    ]) {
      final profile = AuthProfile.fromResponse({
        ...profileResponse(),
        'role': 'STYLE_CONFIGURATOR',
        'permissions': ['CONFIGURE'],
        ...extra,
      });
      expect(profile.hasModule('tags'), isFalse);
    }
    final missing = profileResponse()..remove('modules');
    expect(() => AuthProfile.fromResponse(missing), throwsA(isA<ApiFailure>()));
    expect(
      () => AuthProfile.fromResponse({...profileResponse(), 'modules': null}),
      throwsA(isA<ApiFailure>()),
    );
  });

  test('malformed module grants are rejected', () {
    for (final modules in <Object>[
      'tags',
      ['tags'],
      [
        {'name': 'tags'},
      ],
      [
        {'key': ''},
      ],
    ]) {
      expect(
        () => AuthProfile.fromResponse({
          ...profileResponse(),
          'modules': modules,
        }),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.kind,
            'kind',
            ApiFailureKind.invalidResponse,
          ),
        ),
      );
    }
  });

  test('scan API errors prefer detail and preserve backend wording', () async {
    final api = HttpAuthApi(
      baseUrl: 'https://backend.example',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'detail': 'Tag 04:AB is retired and cannot be used.',
            'message': 'Different message',
            'title': 'Conflict',
            'code': 'NFC_RETIRED',
          }),
          409,
        ),
      ),
    );
    addTearDown(api.close);
    await expectLater(
      api.request(
        'access',
        'nfc/resolve',
        method: 'POST',
        body: {'uid': '04:AB'},
      ),
      throwsA(
        isA<ApiFailure>().having(
          (error) => error.message,
          'message',
          'Tag 04:AB is retired and cannot be used.',
        ),
      ),
    );
  });

  test('error aliases cannot replace the ProblemDetail detail field', () async {
    for (final key in ['message', 'title', 'error']) {
      final api = HttpAuthApi(
        baseUrl: 'https://backend.example',
        client: MockClient(
          (_) async => http.Response(jsonEncode({key: 'Alias message'}), 409),
        ),
      );
      addTearDown(api.close);
      await expectLater(
        api.request(
          'access',
          'nfc/resolve',
          method: 'POST',
          body: {'uid': '04AA'},
        ),
        throwsA(
          isA<ApiFailure>()
              .having(
                (error) => error.kind,
                'kind',
                ApiFailureKind.invalidResponse,
              )
              .having((error) => error.message, 'message', isNull),
        ),
      );
    }
  });

  test('ProblemDetail fieldErrors preserve tag editor field names', () async {
    final api = HttpAuthApi(
      baseUrl: 'https://backend.example',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'detail': 'Request validation failed',
            'fieldErrors': {
              'name': 'Name is required',
              'uid': 'UID is required',
            },
          }),
          400,
        ),
      ),
    );
    addTearDown(api.close);
    await expectLater(
      api.request(
        'access',
        'nfc-tags',
        method: 'POST',
        body: {'name': '', 'uid': ''},
      ),
      throwsA(
        isA<ApiFailure>().having((error) => error.fieldErrors, 'fieldErrors', {
          'name': 'Name is required',
          'uid': 'UID is required',
        }),
      ),
    );
  });

  test('debug launches load the backend from the bundled config', () async {
    final config =
        jsonDecode(await rootBundle.loadString('config/development.json'))
            as Map<String, dynamic>;
    final configuredBase = Uri.parse(config['API_BASE_URL'] as String);
    final api = await HttpAuthApi.fromConfiguration(
      client: MockClient((request) async {
        expect(
          request.url.toString(),
          configuredBase
              .resolve('/api/${config['API_VERSION']}/auth/login')
              .toString(),
        );
        expect(jsonDecode(request.body)['clientType'], 'PAD');
        return http.Response(jsonEncode(loginResponse()), 200);
      }),
    );
    addTearDown(api.close);
    expect((await api.login('operator', 'password')).value, 'access');
  });

  test(
    'token, password and logout requests match the portal contract',
    () async {
      final paths = <String>[];
      final api = HttpAuthApi(
        baseUrl: 'https://backend.example',
        client: MockClient((request) async {
          paths.add(request.url.path);
          expect(request.method, 'POST');
          expect(request.headers['Content-Type'], 'application/json');
          if (request.url.path.endsWith('/refresh')) {
            expect(request.headers['Authorization'], isNull);
            expect(jsonDecode(request.body), {'refreshToken': 'refresh'});
            return http.Response(jsonEncode(loginResponse()), 200);
          }
          expect(request.headers['Authorization'], 'Bearer access');
          if (request.url.path.endsWith('/refresh-tokens')) {
            expect(request.body, isEmpty);
            return http.Response(
              jsonEncode({
                'refreshToken': 'refresh',
                'expiresAt': DateTime.now()
                    .toUtc()
                    .add(const Duration(days: 1))
                    .toIso8601String(),
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/change-password')) {
            expect(jsonDecode(request.body), {
              'currentPassword': ' old ',
              'newPassword': ' new ',
            });
            return http.Response(
              jsonEncode({
                'changed': true,
                'authentication': {
                  ...loginResponse(),
                  'accessToken': 'replacement-access',
                },
              }),
              200,
            );
          }
          expect(request.url.path, '/api/v1/auth/logout');
          expect(jsonDecode(request.body), {'refreshToken': 'refresh'});
          return http.Response('', 204);
        }),
      );
      addTearDown(api.close);
      expect((await api.issueRefreshToken('access')).value, 'refresh');
      expect((await api.refresh('refresh')).value, 'access');
      expect(
        (await api.changePassword('access', ' old ', ' new ')).value,
        'replacement-access',
      );
      await api.logout('access', 'refresh');
      expect(paths, [
        '/api/v1/auth/refresh-tokens',
        '/api/v1/auth/refresh',
        '/api/v1/auth/change-password',
        '/api/v1/auth/logout',
      ]);
    },
  );

  test(
    'login uses PAD, trims the username and preserves password whitespace',
    () async {
      final api = HttpAuthApi(
        baseUrl: 'https://backend.example/',
        client: MockClient((request) async {
          expect(
            request.url.toString(),
            'https://backend.example/api/v1/auth/login',
          );
          expect(jsonDecode(request.body), {
            'username': 'operator',
            'password': ' password ',
            'clientType': 'PAD',
          });
          expect(request.headers['Authorization'], isNull);
          expect(request.followRedirects, isFalse);
          return http.Response(jsonEncode(loginResponse()), 200);
        }),
      );
      addTearDown(api.close);
      expect((await api.login(' operator ', ' password ')).value, 'access');
    },
  );

  test('authenticated endpoints use bearer authorization', () async {
    final api = HttpAuthApi(
      baseUrl: 'https://backend.example',
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/auth/me');
        expect(request.headers['Authorization'], 'Bearer access');
        return http.Response(jsonEncode(profileResponse()), 200);
      }),
    );
    addTearDown(api.close);
    expect((await api.profile('access')).username, 'operator');
  });

  test(
    'wrong current password retains backend validation and error code',
    () async {
      final api = HttpAuthApi(
        baseUrl: 'https://backend.example',
        client: MockClient((request) async {
          expect(jsonDecode(request.body), {
            'currentPassword': 'old',
            'newPassword': 'new',
          });
          return http.Response(
            jsonEncode({
              'code': 'AUTHENTICATION_FAILED',
              'detail': 'Current password is incorrect',
              'fieldErrors': {'currentPassword': 'Check this password'},
            }),
            401,
          );
        }),
      );
      addTearDown(api.close);
      await expectLater(
        api.changePassword('access', 'old', 'new'),
        throwsA(
          isA<ApiFailure>()
              .having((error) => error.kind, 'kind', ApiFailureKind.credentials)
              .having((error) => error.code, 'code', 'AUTHENTICATION_FAILED')
              .having(
                (error) => error.fieldErrors['currentPassword'],
                'field',
                'Check this password',
              ),
        ),
      );
    },
  );

  test(
    'malformed success and changed false cannot complete a password change',
    () async {
      for (final body in [
        {'changed': 'true'},
        {'changed': false},
        {'changed': true},
        {'changed': true, 'authentication': null},
        {
          'changed': true,
          'authentication': {...loginResponse(), 'tokenType': 'Basic'},
        },
      ]) {
        final api = HttpAuthApi(
          baseUrl: 'https://backend.example',
          client: MockClient((_) async => http.Response(jsonEncode(body), 200)),
        );
        addTearDown(api.close);
        await expectLater(
          api.changePassword('access', 'old', 'new'),
          throwsA(isA<ApiFailure>()),
        );
      }
    },
  );

  test('HTML server errors are not displayed as messages', () async {
    final api = HttpAuthApi(
      baseUrl: 'https://backend.example',
      client: MockClient(
        (_) async => http.Response('<html>server details</html>', 500),
      ),
    );
    addTearDown(api.close);
    await expectLater(
      api.login('operator', 'password'),
      throwsA(
        isA<ApiFailure>().having((error) => error.message, 'message', isNull),
      ),
    );
  });

  test(
    'factory LAN configuration permits HTTP when explicitly enabled',
    () async {
      final requests = <Uri>[];
      final api = HttpAuthApi.fromEnvironment(
        defaults: {
          'API_BASE_URL': 'http://192.168.0.200',
          'ALLOW_INSECURE_API': true,
        },
        client: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path.endsWith('/auth/login')) {
            return http.Response(jsonEncode(loginResponse()), 200);
          }
          expect(request.headers['Authorization'], 'Bearer access');
          return http.Response('{"items":[]}', 200);
        }),
      );
      addTearDown(api.close);
      expect(api.allowInsecure, isTrue);
      expect((await api.login('operator', '1234')).value, 'access');
      await api.request('access', 'styles');
      expect(requests.map((uri) => uri.toString()), [
        'http://192.168.0.200/api/v1/auth/login',
        'http://192.168.0.200/api/v1/styles',
      ]);
    },
  );

  test('invalid deployment configuration never sends credentials', () async {
    for (final base in [
      '',
      'http://backend.example',
      'https://user:password@backend.example',
    ]) {
      final api = HttpAuthApi(
        baseUrl: base,
        client: MockClient(
          (_) async => throw StateError('Must not send a request'),
        ),
      );
      addTearDown(api.close);
      await expectLater(
        api.login('operator', 'password'),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.kind,
            'kind',
            ApiFailureKind.configuration,
          ),
        ),
      );
    }
  });

  test(
    'profile requires only the backend mandatory initial/reset change flag',
    () {
      final profile = AuthProfile.fromResponse({
        ...profileResponse(),
        'must_change_password': true,
      });
      expect(profile.mustChangePassword, isTrue);
      expect(
        AuthProfile.fromResponse(profileResponse()).mustChangePassword,
        isFalse,
      );
    },
  );

  test('PC profiles and inactive accounts cannot open NW Pad', () {
    for (final overrides in [
      {'clientType': 'PC'},
      {'enabled': false},
      {'status': 'INACTIVE'},
    ]) {
      expect(
        () => AuthProfile.fromResponse({...profileResponse(), ...overrides}),
        throwsA(
          isA<ApiFailure>().having(
            (error) => error.kind,
            'kind',
            ApiFailureKind.access,
          ),
        ),
      );
    }
  });
}
