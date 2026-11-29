// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

// Serv8:Desk smoke test.
//
// The desk bootstraps through `fetchRuntimeContext`, which has no network under
// the test harness, so `DeskApp` renders its fail-closed error scaffold. That
// path is the assertion: an unresolvable host must never render a guessed
// instance.
//
// A second test drives the typed client against a fake transport and proves the
// wire contract: `/proxy/ticket/v1/incidents` is what a queue load requests, and
// a triage is a PATCH (the verb the SDK client does not name).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentin8/sentin8.dart';

import 'package:serv8_desk/app.dart';
import 'package:serv8_desk/bff_transport.dart';
import 'package:serv8_desk/desk_client.dart';
import 'package:serv8_desk/models.dart';

/// A transport that records requests and answers from a lookup table.
class _FakeTransport {
  final List<String> calls = [];
  final Map<String, BffResult> answers;

  _FakeTransport(this.answers);

  BffTransport call({
    required String bffBaseUrl,
    required String serviceName,
    String? csrfToken,
    String? correlationId,
  }) =>
      _FakeClient(this, serviceName);
}

class _FakeClient implements BffTransport {
  _FakeClient(this._owner, this._service);

  final _FakeTransport _owner;
  final String _service;

  @override
  Future<BffResult> get(String path, {Map<String, String>? query}) async {
    _owner.calls.add('GET /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> post(String path, {Map<String, dynamic>? body}) async {
    _owner.calls.add('POST /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> put(String path, {Map<String, dynamic>? body}) async {
    _owner.calls.add('PUT /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> delete(String path) async {
    _owner.calls.add('DELETE /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> patch(String path, {Map<String, dynamic>? body}) async {
    _owner.calls.add('PATCH /proxy/$_service$path');
    return _answer(path);
  }

  BffResult _answer(String path) =>
      _owner.answers[path] ?? const BffResult(200, <dynamic>[]);
}

Ticket _ticket({
  String state = 'new',
  int? priority,
}) =>
    Ticket.fromJson({
      'id': '11111111-1111-1111-1111-111111111111',
      'ticket_type': 'incident',
      'state': state,
      'title': 'Email is down',
      'body': 'Nobody can send mail since 09:00.',
      'requester_sub': 'sub-requester',
      'priority': priority,
      'channel': 'email',
      'service_level_id': null,
      'commitment_rule_id': null,
      'next_escalation_at': '2026-11-28T12:00:00Z',
      'tto_passed': false,
      'ttu_passed': false,
      'ttr_passed': false,
      'escalated': false,
      'awaiting_approval': false,
      'pending_total_minutes': 0,
      'clock_paused': false,
      'opened_at': '2026-11-28T09:00:00Z',
    });

void main() {
  testWidgets('DeskApp fails closed when the host is not an instance', (
    tester,
  ) async {
    await tester.pumpWidget(const DeskApp());
    // Let the bootstrap fetch fail and the state settle.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    // The fail-closed scaffold is the assertion.
    expect(find.textContaining('not an enrolled'), findsOneWidget);
    expect(find.textContaining('Starting Serv8:Desk'), findsNothing);
  });

  test('the queue load asks the ticket service through the proxy', () async {
    final fake = _FakeTransport({
      '/v1/incidents': BffResult(200, [
        {
          'id': '11111111-1111-1111-1111-111111111111',
          'ticket_type': 'incident',
          'state': 'new',
          'title': 'Email is down',
          'body': 'b',
          'requester_sub': 's',
          'channel': 'email',
          'opened_at': '2026-11-28T09:00:00Z',
        },
      ]),
    });
    final client = DeskClient(
      bffBaseUrl: 'https://bff.example.test',
      transport: fake.call,
    );

    final tickets = await client.listTickets();
    expect(tickets, hasLength(1));
    expect(tickets.first.title, 'Email is down');
    expect(fake.calls.single, startsWith('GET /proxy/ticket/v1/incidents'));
  });

  test('triage uses PATCH, which the SDK client does not name', () async {
    final fake = _FakeTransport({
      '/v1/incidents/11111111-1111-1111-1111-111111111111': BffResult(200, {
        'id': '11111111-1111-1111-1111-111111111111',
        'ticket_type': 'incident',
        'state': 'triaged',
        'title': 'Email is down',
        'body': 'b',
        'requester_sub': 's',
        'channel': 'email',
        'priority': 2,
        'opened_at': '2026-11-28T09:00:00Z',
      }),
    });
    final client = DeskClient(
      bffBaseUrl: 'https://bff.example.test',
      transport: fake.call,
    );

    final triaged = await client.triage(
      '11111111-1111-1111-1111-111111111111',
      priority: 2,
    );
    expect(triaged.state, 'triaged');
    expect(fake.calls.single, startsWith('PATCH /proxy/ticket/v1/incidents/'));
  });

  test('a gated resolve that parks is a successful call', () async {
    final fake = _FakeTransport({
      '/v1/incidents/x/resolve': const BffResult(202, {'park': 'confidence'}),
    });
    final client = DeskClient(
      bffBaseUrl: 'https://bff.example.test',
      transport: fake.call,
    );

    final applied = await client.resolve(
      'x',
      resolutionCode: 'fixed',
      idempotencyKey: 'k1',
    );
    expect(applied, isFalse, reason: 'a park is not an error');
  });

  test('a 403 surfaces as a forbidden, not a generic failure', () async {
    final fake = _FakeTransport({
      '/v1/problems': const BffResult(403, {'error': 'forbidden'}),
    });
    final client = DeskClient(
      bffBaseUrl: 'https://bff.example.test',
      transport: fake.call,
    );

    await expectLater(
      client.listProblems(),
      throwsA(isA<DeskApiException>()
          .having((e) => e.isForbidden, 'isForbidden', isTrue)),
    );
  });

  test('ticket breach is any missed clock', () {
    expect(_ticket().breached, isFalse);
    expect(_ticket(state: 'triaged', priority: 1).triageable, isFalse);
    expect(_ticket().triageable, isTrue);
  });

  test('BffResult treats only 2xx as ok', () {
    expect(const BffResult(204, null).ok, isTrue);
    expect(const BffResult(202, null).ok, isTrue);
    expect(const BffResult(403, null).ok, isFalse);
    expect(const BffResult(403, null).forbidden, isTrue);
  });
}
