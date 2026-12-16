// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AuraRegistrationException implements Exception {
  final String code;
  const AuraRegistrationException(this.code);
}

/// Handles only the supported invitation-token UIA flow. Never sends a
/// password or token to an endpoint other than the configured HTTPS server.
Future<void> registerAuraAccount({
  required http.Client transport,
  required Uri homeserver,
  required String username,
  required String password,
  required String invitation,
}) async {
  if (homeserver.scheme != 'https' || homeserver.host.isEmpty ||
      homeserver.userInfo.isNotEmpty) {
    throw const AuraRegistrationException('INVALID_SERVER');
  }
  final uri = homeserver.resolve('/_matrix/client/v3/register');
  final payload = <String, dynamic>{
    'username': username,
    'password': password,
    'inhibit_login': true,
  };
  Future<http.Response> post(Map<String, dynamic> body) async {
    final request = http.Request('POST', uri)
      ..followRedirects = false
      ..headers.addAll({'Content-Type': 'application/json', 'Accept': 'application/json'})
      ..body = jsonEncode(body);
    return transport.send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 90));
  }

  Map<String, dynamic> parse(http.Response response) {
    try {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) return data;
    } on FormatException {
      // Railway or another proxy can return HTML during a cold start.
    }
    throw const AuraRegistrationException('SERVER_UNAVAILABLE');
  }

  var response = await post(payload);
  String? previousSession;
  final sentStages = <String>{};
  for (var step = 0; step < 4; step++) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = parse(response);
      if (data['user_id'] is! String) {
        throw const AuraRegistrationException('INVALID_RESPONSE');
      }
      return;
    }
    if (response.statusCode == 429) {
      throw const AuraRegistrationException('M_LIMIT_EXCEEDED');
    }
    if (response.statusCode >= 500) {
      throw const AuraRegistrationException('SERVER_UNAVAILABLE');
    }
    final data = parse(response);
    final code = data['errcode'];
    if (code is String) throw AuraRegistrationException(code);
    final session = data['session'];
    if (response.statusCode != 401 || session is! String ||
        session.isEmpty || (previousSession != null && previousSession != session)) {
      throw const AuraRegistrationException('INVALID_RESPONSE');
    }
    previousSession = session;
    final completed = data['completed'] is List
        ? (data['completed'] as List).whereType<String>().toSet()
        : <String>{};
    final flows = data['flows'];
    if (flows is! List) throw const AuraRegistrationException('UNSUPPORTED_FLOW');
    List<String>? stages;
    for (final flow in flows) {
      if (flow is! Map || flow['stages'] is! List) continue;
      final rawStages = flow['stages'] as List;
      final candidate = rawStages.whereType<String>().toList();
      if (candidate.length == rawStages.length &&
          candidate.contains('m.login.registration_token') &&
          candidate.every((s) => s == 'm.login.registration_token' || s == 'm.login.dummy')) {
        stages = candidate;
        break;
      }
    }
    if (stages == null) throw const AuraRegistrationException('UNSUPPORTED_FLOW');
    final remaining = stages.where((stage) => !completed.contains(stage)).toList();
    if (remaining.isEmpty || !sentStages.add(remaining.first)) {
      throw const AuraRegistrationException('INCOMPLETE_FLOW');
    }
    final next = remaining.first;
    response = await post({
      ...payload,
      'auth': {
        'type': next,
        'session': session,
        if (next == 'm.login.registration_token') 'token': invitation,
      },
    });
  }
  throw const AuraRegistrationException('INCOMPLETE_FLOW');
}
