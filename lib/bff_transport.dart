// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The desk's HTTP seam over the Sentin8 BFF client.
///
/// `sentin8::BffApiClient` composes `/proxy/{service}/...`, sets the cookie or
/// session credential, and attaches correlation and CSRF headers. It exposes
/// `get`/`post`/`put`/`delete` but not `patch`, and triage is a `PATCH`, so
/// this layer calls `sendRequest` for that one verb and keeps the same wire
/// contract for the rest.
///
/// The factory is injectable so widget tests drive the whole app against a
/// fake transport - no network, no token, and the same code path the browser
/// runs (`serv8-desk/DESIGN.md` §5).
library;

import 'dart:convert' as convert;

import 'package:sentin8/sentin8.dart';

/// One BFF response: the status and the decoded JSON body (or null).
class BffResult {
  final int status;
  final dynamic body;

  const BffResult(this.status, this.body);

  bool get ok => status >= 200 && status < 300;

  /// Whether the caller was refused for lack of scope.
  bool get forbidden => status == 403;

  @override
  String toString() => 'BffResult($status)';
}

/// A single-service transport.
class BffTransport {
  BffTransport({
    required String bffBaseUrl,
    required String serviceName,
    String? csrfToken,
    String? correlationId,
  }) : _client = BffApiClient(
          bffBaseUrl: bffBaseUrl,
          serviceName: serviceName,
          csrfToken: csrfToken,
          correlationId: correlationId,
        );

  final BffApiClient _client;

  Future<BffResult> get(String path,
          {Map<String, String>? query}) async =>
      _wrap(await _client.get(path, queryParams: query));

  Future<BffResult> post(String path, {Map<String, dynamic>? body}) async =>
      _wrap(await _client.post(path, body: body));

  Future<BffResult> put(String path, {Map<String, dynamic>? body}) async =>
      _wrap(await _client.put(path, body: body));

  Future<BffResult> delete(String path) async =>
      _wrap(await _client.delete(path));

  /// `PATCH`, which the SDK client surface does not expose as a named verb.
  Future<BffResult> patch(String path, {Map<String, dynamic>? body}) async {
    final url = Uri.parse(_client.buildUrl(path));
    final r = await _client.sendRequest(
      'PATCH',
      url,
      headers: _client.headers(mutating: true),
      body: body == null ? null : _jsonEncode(body),
    );
    return _wrap(r);
  }

  static BffResult _wrap(ApiResponse r) {
    // The SDK unwraps a `{success, data}` envelope and wraps a bare array as
    // `{data: [...]}`. Callers see `body` as either a map or a list.
    if (r.isSuccess) {
      final data = r.data;
      final inner = data != null ? data['data'] : null;
      return BffResult(r.statusCode, inner ?? data);
    }
    return BffResult(r.statusCode, r.error ?? r.data);
  }
}

/// Builds one transport per service. Injected so tests can substitute a fake.
typedef TransportFactory = BffTransport Function({
  required String bffBaseUrl,
  required String serviceName,
  String? csrfToken,
  String? correlationId,
});

/// The production factory: a real BFF client per call.
BffTransport defaultTransport({
  required String bffBaseUrl,
  required String serviceName,
  String? csrfToken,
  String? correlationId,
}) =>
    BffTransport(
      bffBaseUrl: bffBaseUrl,
      serviceName: serviceName,
      csrfToken: csrfToken,
      correlationId: correlationId,
    );

String _jsonEncode(Map<String, dynamic> body) {
  // Local import keeps the SDK surface the only public dependency of callers.
  return convert.jsonEncode(body);
}
