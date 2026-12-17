import 'dart:convert';
import 'package:fluffychat/pages/intro/aura_registration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final home = Uri.parse('https://example.org');
  Future<void> register(http.Client transport, {Uri? server}) =>
      registerAuraAccount(
        transport: transport,
        homeserver: server ?? home,
        username: 'alice',
        password: 'long-test-password',
        invitation: 'test-invite',
      );
  http.Response jsonResponse(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
  Map<String, dynamic> challenge({
    List<String> completed = const [],
    String session = 'abc',
  }) => {
    'session': session,
    'completed': completed,
    'flows': [
      {
        'stages': ['m.login.registration_token', 'm.login.dummy'],
      },
    ],
  };

  test(
    'token then dummy completes registration and preserves request fields',
    () async {
      var calls = 0;
      final client = MockClient((request) async {
        expect(request.url, home.resolve('/_matrix/client/v3/register'));
        final body = jsonDecode(request.body) as Map;
        expect(body['username'], 'alice');
        expect(body['inhibit_login'], true);
        calls++;
        if (calls == 1) {
          expect(body.containsKey('auth'), false);
          return jsonResponse(401, challenge());
        }
        if (calls == 2) {
          expect(body['auth'], {
            'session': 'abc',
            'type': 'm.login.registration_token',
            'token': 'test-invite',
          });
          return jsonResponse(
            401,
            challenge(completed: ['m.login.registration_token']),
          );
        }
        expect(body['auth'], {'session': 'abc', 'type': 'm.login.dummy'});
        return jsonResponse(200, {'user_id': '@alice:example.org'});
      });
      await register(client);
      expect(calls, 3);
    },
  );

  test('rejects wrong invitation without repeating stage', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      if (calls == 1) return jsonResponse(401, challenge());
      return jsonResponse(401, {...challenge(), 'errcode': 'M_FORBIDDEN'});
    });
    await expectLater(
      register(client),
      throwsA(
        isA<AuraRegistrationException>().having(
          (e) => e.code,
          'code',
          'M_FORBIDDEN',
        ),
      ),
    );
    expect(calls, 2);
  });

  test('stops on repeated challenge', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return jsonResponse(401, challenge());
    });
    await expectLater(
      register(client),
      throwsA(isA<AuraRegistrationException>()),
    );
    expect(calls, 2);
  });

  test('rejects switched session', () async {
    var calls = 0;
    final client = MockClient(
      (_) async => jsonResponse(
        401,
        ++calls == 1
            ? challenge()
            : challenge(
                session: 'changed',
                completed: ['m.login.registration_token'],
              ),
      ),
    );
    await expectLater(
      register(client),
      throwsA(isA<AuraRegistrationException>()),
    );
    expect(calls, 2);
  });

  test('handles exhausted username and rate limit', () async {
    for (final entry in [(400, 'M_USER_IN_USE'), (429, 'M_LIMIT_EXCEEDED')]) {
      await expectLater(
        register(
          MockClient(
            (_) async => jsonResponse(entry.$1, {'errcode': entry.$2}),
          ),
        ),
        throwsA(
          isA<AuraRegistrationException>().having(
            (e) => e.code,
            'code',
            entry.$2,
          ),
        ),
      );
    }
  });

  test('handles proxy HTML and refuses insecure server', () async {
    await expectLater(
      register(
        MockClient((_) async => http.Response('<html>Unavailable</html>', 502)),
      ),
      throwsA(
        isA<AuraRegistrationException>().having(
          (e) => e.code,
          'code',
          'SERVER_UNAVAILABLE',
        ),
      ),
    );
    await expectLater(
      register(
        MockClient((_) async => throw StateError('must not send')),
        server: Uri.parse('http://example.org'),
      ),
      throwsA(isA<AuraRegistrationException>()),
    );
  });

  test('does not follow redirects or resubmit secrets', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      expect(request.followRedirects, false);
      return http.Response(
        '',
        307,
        headers: {'location': 'https://other.example/register'},
      );
    });
    await expectLater(
      register(client),
      throwsA(isA<AuraRegistrationException>()),
    );
    expect(calls, 1);
  });

  test('accepts a token-only flow without requiring dummy', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      if (calls == 1) {
        return jsonResponse(401, {
          'session': 'abc',
          'flows': [
            {
              'stages': ['m.login.registration_token'],
            },
          ],
        });
      }
      return jsonResponse(200, {'user_id': '@alice:example.org'});
    });
    await register(client);
    expect(calls, 2);
  });

  test('rejects unsupported auth flow and invalid success response', () async {
    await expectLater(
      register(
        MockClient(
          (_) async => jsonResponse(401, {
            'session': 'abc',
            'flows': [
              {
                'stages': ['m.login.dummy'],
              },
            ],
          }),
        ),
      ),
      throwsA(isA<AuraRegistrationException>()),
    );
    await expectLater(
      register(MockClient((_) async => jsonResponse(200, {}))),
      throwsA(isA<AuraRegistrationException>()),
    );
  });
}
