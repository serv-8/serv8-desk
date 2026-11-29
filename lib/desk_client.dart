// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Serv8:Desk's typed BFF client.
///
/// Every call rides `sentin8::BffApiClient`, which builds
/// `/proxy/{service}/{path}` and lets the BFF attach the server-side token.
/// The desk never speaks to a service directly and never holds a token
/// (`serv8/DESIGN.md` §4, §5; sentin8 architecture principles §Flutter).
///
/// The proxy's `{service}` segment is the service's enrolled identity without
/// its vertical prefix (`serv8-ticket` → `ticket`), which is what
/// `resolve_service_identity` canonicalizes on the BFF side.
library;

import 'bff_transport.dart';
import 'models.dart';

/// The services the desk reads, each behind one `BffApiClient`.
class DeskClient {
  DeskClient({
    required String bffBaseUrl,
    String? csrfToken,
    String? correlationId,
    TransportFactory? transport,
  })  : _bffBaseUrl = bffBaseUrl,
        _csrf = csrfToken,
        _correlationId = correlationId,
        _transport = transport ?? defaultTransport;

  final String _bffBaseUrl;
  final String? _csrf;
  final String? _correlationId;
  final TransportFactory _transport;

  BffTransport _svc(String name) => _transport(
        bffBaseUrl: _bffBaseUrl,
        serviceName: name,
        csrfToken: _csrf,
        correlationId: _correlationId,
      );

  // ── ticket ───────────────────────────────────────────────────────────────

  /// `GET /v1/incidents?state=&limit=`
  Future<List<Ticket>> listTickets({String? state, int limit = 100}) async {
    final r = await _svc('ticket').get('/v1/incidents', query: {
      if (state != null) 'state': state,
      'limit': '$limit',
    });
    return _list(r, Ticket.fromJson);
  }

  /// `GET /v1/incidents/{id}`
  Future<Ticket> getTicket(String id) async {
    final r = await _svc('ticket').get('/v1/incidents/$id');
    return Ticket.fromJson(_one(r));
  }

  /// `PATCH /v1/incidents/{id}` - triage. Only a `new` ticket accepts this.
  Future<Ticket> triage(
    String id, {
    String? ticketType,
    int? priority,
    String? itemId,
    String? urgency,
    String? impact,
    String? assignedSub,
  }) async {
    final r = await _svc('ticket').patch('/v1/incidents/$id', body: {
      if (ticketType != null) 'ticket_type': ticketType,
      if (priority != null) 'priority': priority,
      if (itemId != null) 'item_id': itemId,
      if (urgency != null) 'urgency': urgency,
      if (impact != null) 'impact': impact,
      if (assignedSub != null) 'assigned_sub': assignedSub,
    });
    return Ticket.fromJson(_one(r));
  }

  /// `POST /v1/incidents/{id}/transition` - a state move.
  Future<void> transition(String id, String to, {String? resolutionCode}) async {
    final r = await _svc('ticket').post('/v1/incidents/$id/transition', body: {
      'to': to,
      if (resolutionCode != null) 'resolution_code': resolutionCode,
    });
    _ensureOk(r);
  }

  /// `POST /v1/incidents/{id}/resolve` - a resolution that asks the gate first.
  ///
  /// Returns `true` when the write applied, `false` when the gate parked it
  /// (HTTP 202). A park is a successful call: the ticket is in
  /// `awaiting_approval` and a human decides.
  Future<bool> resolve(
    String id, {
    required String resolutionCode,
    int? confidenceBp,
    required String idempotencyKey,
  }) async {
    final r = await _svc('ticket').post('/v1/incidents/$id/resolve', body: {
      'resolution_code': resolutionCode,
      'idempotency_key': idempotencyKey,
      if (confidenceBp != null) 'confidence_bp': confidenceBp,
    });
    if (r.status == 202) return false;
    _ensureOk(r);
    return true;
  }

  /// `GET /v1/incidents/{id}/messages`
  Future<List<TicketMessage>> listMessages(String id) async {
    final r = await _svc('ticket').get('/v1/incidents/$id/messages');
    return _list(r, TicketMessage.fromJson);
  }

  /// `POST /v1/incidents/{id}/messages`
  Future<void> appendMessage(
    String id, {
    required String body,
    String authorKind = 'human',
    bool internal = false,
  }) async {
    final r = await _svc('ticket').post('/v1/incidents/$id/messages', body: {
      'body': body,
      'author_kind': authorKind,
      'internal': internal,
    });
    _ensureOk(r);
  }

  /// `GET /v1/major-incidents`
  Future<List<MajorIncident>> listMajorIncidents() async {
    final r = await _svc('ticket').get('/v1/major-incidents');
    return _list(r, MajorIncident.fromJson);
  }

  /// `POST /v1/major-incidents`
  Future<void> declareMajor({
    required String title,
    required String itemId,
    List<String> ticketIds = const [],
  }) async {
    final r = await _svc('ticket').post('/v1/major-incidents', body: {
      'title': title,
      'item_id': itemId,
      'ticket_ids': ticketIds,
    });
    _ensureOk(r);
  }

  // ── problem ──────────────────────────────────────────────────────────────

  /// `GET /v1/problems`
  Future<List<Problem>> listProblems() async {
    final r = await _svc('problem').get('/v1/problems');
    return _list(r, Problem.fromJson);
  }

  /// `POST /v1/problems/{id}/confirm`
  Future<void> confirmProblem(String id, {String? rootCause}) async {
    final r = await _svc('problem').post('/v1/problems/$id/confirm', body: {
      if (rootCause != null) 'root_cause': rootCause,
    });
    _ensureOk(r);
  }

  /// `POST /v1/known-errors/lookup` - the KEDB search a triager runs.
  Future<KnownErrorLookup> lookupKnownErrors({
    required String text,
    String? itemId,
    double minSimilarity = 0.2,
  }) async {
    final r = await _svc('problem').post('/v1/known-errors/lookup', body: {
      'text': text,
      if (itemId != null) 'item_id': itemId,
      'min_similarity': minSimilarity,
    });
    return KnownErrorLookup.fromJson(_one(r));
  }

  // ── cmdb ─────────────────────────────────────────────────────────────────

  /// `GET /v1/cis?class=`
  Future<List<Ci>> listCis({String? className}) async {
    final r = await _svc('cmdb').get('/v1/cis', query: {
      if (className != null) 'class': className,
    });
    return _list(r, Ci.fromJson);
  }

  /// `POST /v1/blast-radius`
  Future<BlastRadius> blastRadius(
    String rootCi, {
    int depth = 3,
    String direction = 'downstream',
    bool refresh = false,
  }) async {
    final r = await _svc('cmdb').post('/v1/blast-radius', body: {
      'root_ci': rootCi,
      'depth': depth,
      'direction': direction,
      'refresh': refresh,
    });
    return BlastRadius.fromJson(_one(r));
  }

  /// `GET /v1/drift`
  Future<List<DriftFinding>> listDrift() async {
    final r = await _svc('cmdb').get('/v1/drift');
    return _list(r, DriftFinding.fromJson);
  }

  /// `POST /v1/drift/{id}/decide`
  Future<void> decideDrift(String id, {required bool accept}) async {
    final r = await _svc('cmdb').post('/v1/drift/$id/decide', body: {
      'accept': accept,
    });
    _ensureOk(r);
  }

  // ── change ───────────────────────────────────────────────────────────────

  /// `GET /v1/changes`
  Future<List<Change>> listChanges() async {
    final r = await _svc('change').get('/v1/changes');
    return _list(r, Change.fromJson);
  }

  /// `POST /v1/changes`
  Future<Change> createChange({
    required String changeType,
    required String title,
    String? implementationPlan,
    String? rollbackPlan,
    String? itemId,
    List<String> targetCis = const [],
  }) async {
    final r = await _svc('change').post('/v1/changes', body: {
      'change_type': changeType,
      'title': title,
      if (implementationPlan != null) 'implementation_plan': implementationPlan,
      if (rollbackPlan != null) 'rollback_plan': rollbackPlan,
      if (itemId != null) 'item_id': itemId,
      'target_cis': targetCis,
    });
    return Change.fromJson(_one(r));
  }

  // ── secops ───────────────────────────────────────────────────────────────

  /// `GET /v1/security-incidents`
  Future<List<SecurityCase>> listSecurityCases() async {
    final r = await _svc('secops').get('/v1/security-incidents');
    return _list(r, SecurityCase.fromJson);
  }

  /// `POST /v1/security-incidents/{id}/containment` - proposes; approval is a
  /// separate gated call so the proposer never approves their own action.
  Future<void> proposeContainment(
    String id, {
    required String kind,
    required Map<String, dynamic> target,
  }) async {
    final r = await _svc('secops').post(
      '/v1/security-incidents/$id/containment',
      body: {'kind': kind, 'target': target},
    );
    _ensureOk(r);
  }

  // ── catalog ──────────────────────────────────────────────────────────────

  /// `GET /v1/items` - the catalogue items a ticket can be classified against.
  Future<List<CatalogItem>> listCatalogItems({String? state}) async {
    final r = await _svc('catalog').get('/v1/items', query: {
      if (state != null) 'state': state,
    });
    return _list(r, CatalogItem.fromJson);
  }

}

/// Throw on a refused or failed call, carrying the status so the UI can
/// distinguish a missing permission (403) from a missing record (404).
void _ensureOk(BffResult r) {
  if (r.ok) return;
  final body = r.body;
  final message =
      body is Map ? (body['message'] ?? body['error'] ?? '$body') : '$body';
  throw DeskApiException('$message', r.status);
}

/// Decode a bare array or a `{items:[...]}` / `{data:[...]}` envelope into a
/// typed list. Services return bare arrays; the transport unwraps the BFF
/// envelope, so both shapes are accepted rather than one being assumed.
List<T> _list<T>(BffResult r, T Function(Map<String, dynamic>) build) {
  _ensureOk(r);
  final body = r.body;
  final raw = body is List
      ? body
      : body is Map
          ? (body['items'] ?? body['rows'] ?? body['data'])
          : null;
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().map(build).toList();
}

/// Decode a single object, unwrapping a `{data:{...}}` envelope when present.
Map<String, dynamic> _one(BffResult r) {
  _ensureOk(r);
  final body = r.body;
  if (body is Map<String, dynamic>) {
    final inner = body['data'];
    if (inner is Map<String, dynamic>) return inner;
    return body;
  }
  throw DeskApiException('expected one object, got ${body.runtimeType}', r.status);
}

/// A refused or failed call.
class DeskApiException implements Exception {
  final String message;
  final int status;

  const DeskApiException(this.message, this.status);

  bool get isForbidden => status == 403;
  bool get isNotFound => status == 404;

  /// A refusal the operator can act on: a missing scope, not a bug.
  String get operatorMessage => isForbidden
      ? 'You do not have the scope for this page. Ask an environment '
          'administrator to grant it.'
      : message;

  @override
  String toString() => 'DeskApiException($status): $message';
}
