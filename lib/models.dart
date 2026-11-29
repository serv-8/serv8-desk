// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Wire models for Serv8:Desk.
///
/// Every class here mirrors a response the services return through the BFF
/// proxy. The field names are the wire names - the desk never invents a
/// projection, because a projection the backend does not serve is a second
/// source of truth (`serv8/DESIGN.md` §4).
///
/// Nullable wire fields stay nullable. A ticket that has not been triaged has
/// no priority, and rendering it as priority 0 would be a lie an operator acts
/// on.
library;

double? _num(dynamic v) => v is num ? v.toDouble() : null;
int? _int(dynamic v) =>
    v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
bool _bool(dynamic v) => v == true;
String _str(dynamic v) => v == null ? '' : v.toString();
List<String> _strs(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : const [];

// ---------------------------------------------------------------------------
// ticket (serv8-ticket)
// ---------------------------------------------------------------------------

/// A ticket as `GET /v1/incidents` returns it.
class Ticket {
  final String id;
  final String ticketType;
  final String state;
  final String title;
  final String body;
  final String requesterSub;
  final int? priority;
  final String channel;
  final String? serviceLevelId;
  final String? commitmentRuleId;
  final DateTime? nextEscalationAt;
  final bool ttoPassed;
  final bool ttuPassed;
  final bool ttrPassed;
  final bool escalated;
  final bool awaitingApproval;
  final int pendingTotalMinutes;
  final bool clockPaused;
  final DateTime? openedAt;

  const Ticket({
    required this.id,
    required this.ticketType,
    required this.state,
    required this.title,
    required this.body,
    required this.requesterSub,
    required this.priority,
    required this.channel,
    required this.serviceLevelId,
    required this.commitmentRuleId,
    required this.nextEscalationAt,
    required this.ttoPassed,
    required this.ttuPassed,
    required this.ttrPassed,
    required this.escalated,
    required this.awaitingApproval,
    required this.pendingTotalMinutes,
    required this.clockPaused,
    required this.openedAt,
  });

  factory Ticket.fromJson(Map<String, dynamic> j) => Ticket(
        id: _str(j['id']),
        ticketType: _str(j['ticket_type']),
        state: _str(j['state']),
        title: _str(j['title']),
        body: _str(j['body']),
        requesterSub: _str(j['requester_sub']),
        priority: _int(j['priority']),
        channel: _str(j['channel']),
        serviceLevelId: j['service_level_id'] as String?,
        commitmentRuleId: j['commitment_rule_id'] as String?,
        nextEscalationAt: DateTime.tryParse(_str(j['next_escalation_at'])),
        ttoPassed: _bool(j['tto_passed']),
        ttuPassed: _bool(j['ttu_passed']),
        ttrPassed: _bool(j['ttr_passed']),
        escalated: _bool(j['escalated']),
        awaitingApproval: _bool(j['awaiting_approval']),
        pendingTotalMinutes: _int(j['pending_total_minutes']) ?? 0,
        clockPaused: _bool(j['clock_paused']),
        openedAt: DateTime.tryParse(_str(j['opened_at'])),
      );

  /// Whether any of the three clocks has been missed. The desk shows this as
  /// one badge rather than three, because an operator triages on it.
  bool get breached => ttoPassed || ttuPassed || ttrPassed;

  /// Whether the ticket can still be triaged - only a `new` ticket can.
  bool get triageable => state == 'new';
}

/// One message in a ticket thread.
class TicketMessage {
  final int seq;
  final String authorSub;
  final String authorKind;
  final String body;
  final bool internal;
  final DateTime? at;

  const TicketMessage({
    required this.seq,
    required this.authorSub,
    required this.authorKind,
    required this.body,
    required this.internal,
    required this.at,
  });

  factory TicketMessage.fromJson(Map<String, dynamic> j) => TicketMessage(
        seq: _int(j['seq']) ?? 0,
        authorSub: _str(j['author_sub']),
        authorKind: _str(j['author_kind']),
        body: _str(j['body']),
        internal: _bool(j['internal']),
        at: DateTime.tryParse(_str(j['at'])),
      );
}

/// The open major-incident board.
class MajorIncident {
  final String id;
  final String title;
  final String state;
  final String? itemId;
  final String? warRoomRef;

  const MajorIncident({
    required this.id,
    required this.title,
    required this.state,
    required this.itemId,
    required this.warRoomRef,
  });

  factory MajorIncident.fromJson(Map<String, dynamic> j) => MajorIncident(
        id: _str(j['id']),
        title: _str(j['title']),
        state: _str(j['state']),
        itemId: j['item_id'] as String?,
        warRoomRef: j['war_room_ref'] as String?,
      );
}

// ---------------------------------------------------------------------------
// problem (serv8-problem)
// ---------------------------------------------------------------------------

/// A problem, candidate or confirmed.
class Problem {
  final String id;
  final String title;
  final String state;
  final int occurrenceCount;
  final String? rootCause;

  const Problem({
    required this.id,
    required this.title,
    required this.state,
    required this.occurrenceCount,
    required this.rootCause,
  });

  factory Problem.fromJson(Map<String, dynamic> j) => Problem(
        id: _str(j['id']),
        title: _str(j['title']),
        state: _str(j['state']),
        occurrenceCount: _int(j['occurrence_count']) ?? 0,
        rootCause: j['root_cause'] as String?,
      );
}

/// A known-error lookup answer.
class KnownErrorLookup {
  final String path;
  final bool bounded;
  final int scanned;
  final String? degradedReason;
  final List<KnownErrorCandidate> candidates;

  const KnownErrorLookup({
    required this.path,
    required this.bounded,
    required this.scanned,
    required this.degradedReason,
    required this.candidates,
  });

  factory KnownErrorLookup.fromJson(Map<String, dynamic> j) {
    final raw = j['candidates'] ?? j['candidate'];
    final list = raw is List
        ? raw
        : raw is Map
            ? [raw]
            : const <dynamic>[];
    return KnownErrorLookup(
      path: _str(j['path']),
      bounded: _bool(j['bounded']),
      scanned: _int(j['scanned']) ?? 0,
      degradedReason: j['degraded_reason'] as String?,
      candidates: list
          .whereType<Map<String, dynamic>>()
          .map(KnownErrorCandidate.fromJson)
          .toList(),
    );
  }
}

/// One known-error candidate inside a lookup answer.
class KnownErrorCandidate {
  final String knownErrorId;
  final double similarity;
  final String workaround;

  const KnownErrorCandidate({
    required this.knownErrorId,
    required this.similarity,
    required this.workaround,
  });

  factory KnownErrorCandidate.fromJson(Map<String, dynamic> j) =>
      KnownErrorCandidate(
        knownErrorId: _str(j['known_error_id']),
        similarity: _num(j['similarity']) ?? 0,
        workaround: _str(j['workaround']),
      );
}

// ---------------------------------------------------------------------------
// cmdb (serv8-cmdb)
// ---------------------------------------------------------------------------

/// A configuration item.
class Ci {
  final String id;
  final String className;
  final String name;
  final String? externalRef;
  final String lifecycle;
  final String? catalogueItemId;
  final int revision;
  final bool passThrough;

  const Ci({
    required this.id,
    required this.className,
    required this.name,
    required this.externalRef,
    required this.lifecycle,
    required this.catalogueItemId,
    required this.revision,
    required this.passThrough,
  });

  factory Ci.fromJson(Map<String, dynamic> j) => Ci(
        id: _str(j['id']),
        className: _str(j['class']),
        name: _str(j['name']),
        externalRef: j['external_ref'] as String?,
        lifecycle: _str(j['lifecycle']),
        catalogueItemId: j['catalogue_item_id'] as String?,
        revision: _int(j['revision']) ?? 0,
        passThrough: _bool(j['pass_through']),
      );
}

/// The result of a blast-radius computation.
class BlastRadius {
  final String rootCi;
  final List<String> affected;
  final int cmdbRevision;
  final int currentRevision;
  final bool stale;
  final bool truncated;
  final bool isComplete;
  final bool isSplit;
  final int maxDepth;
  final DateTime? computedAt;

  const BlastRadius({
    required this.rootCi,
    required this.affected,
    required this.cmdbRevision,
    required this.currentRevision,
    required this.stale,
    required this.truncated,
    required this.isComplete,
    required this.isSplit,
    required this.maxDepth,
    required this.computedAt,
  });

  factory BlastRadius.fromJson(Map<String, dynamic> j) => BlastRadius(
        rootCi: _str(j['root_ci']),
        affected: _strs(j['affected']),
        cmdbRevision: _int(j['cmdb_revision']) ?? 0,
        currentRevision: _int(j['current_revision']) ?? 0,
        stale: _bool(j['stale']),
        truncated: _bool(j['truncated']),
        isComplete: _bool(j['is_complete']),
        isSplit: _bool(j['is_split']),
        maxDepth: _int(j['max_depth']) ?? 0,
        computedAt: DateTime.tryParse(_str(j['computed_at'])),
      );
}

/// An open drift finding.
class DriftFinding {
  final String id;
  final String kind;
  final String? externalRef;
  final String detail;
  final String state;
  final DateTime? createdAt;

  const DriftFinding({
    required this.id,
    required this.kind,
    required this.externalRef,
    required this.detail,
    required this.state,
    required this.createdAt,
  });

  factory DriftFinding.fromJson(Map<String, dynamic> j) => DriftFinding(
        id: _str(j['id']),
        kind: _str(j['kind']),
        externalRef: j['external_ref'] as String?,
        detail: _str(j['detail']),
        state: _str(j['state']),
        createdAt: DateTime.tryParse(_str(j['created_at'])),
      );
}

// ---------------------------------------------------------------------------
// change (serv8-change)
// ---------------------------------------------------------------------------

/// A change record.
class Change {
  final String id;
  final String changeType;
  final String state;
  final String title;
  final String? riskLevel;
  final String? itemId;
  final bool radiusStale;
  final int? radiusRevision;

  const Change({
    required this.id,
    required this.changeType,
    required this.state,
    required this.title,
    required this.riskLevel,
    required this.itemId,
    required this.radiusStale,
    required this.radiusRevision,
  });

  factory Change.fromJson(Map<String, dynamic> j) => Change(
        id: _str(j['id']),
        changeType: _str(j['change_type']),
        state: _str(j['state']),
        title: _str(j['title']),
        riskLevel: j['risk_level'] as String?,
        itemId: j['item_id'] as String?,
        radiusStale: _bool(j['radius_stale']),
        radiusRevision: _int(j['radius_revision']),
      );
}

// ---------------------------------------------------------------------------
// secops (serv8-secops)
// ---------------------------------------------------------------------------

/// A security incident case.
class SecurityCase {
  final String id;
  final String title;
  final String state;
  final String? verdict;
  final String severity;
  final String? analystSub;

  const SecurityCase({
    required this.id,
    required this.title,
    required this.state,
    required this.verdict,
    required this.severity,
    required this.analystSub,
  });

  factory SecurityCase.fromJson(Map<String, dynamic> j) => SecurityCase(
        id: _str(j['id']),
        title: _str(j['title']),
        state: _str(j['state']),
        verdict: j['verdict'] as String?,
        severity: _str(j['severity']),
        analystSub: j['analyst_sub'] as String?,
      );

  /// The scope a reader of this case needs. Named here so the desk's nav can
  /// explain a refusal rather than grey a tab out silently.
  static const readScope = 'serv8:secops:incident:read';
}

// ---------------------------------------------------------------------------
// catalog (serv8-catalog)
// ---------------------------------------------------------------------------

/// A catalogue item.
class CatalogItem {
  final String id;
  final String code;
  final String name;
  final String lifecycle;
  final String? ownerGroup;
  final String? parentId;

  const CatalogItem({
    required this.id,
    required this.code,
    required this.name,
    required this.lifecycle,
    required this.ownerGroup,
    required this.parentId,
  });

  factory CatalogItem.fromJson(Map<String, dynamic> j) => CatalogItem(
        id: _str(j['id']),
        code: _str(j['code']),
        name: _str(j['name']),
        lifecycle: _str(j['lifecycle']),
        ownerGroup: j['owner_group'] as String?,
        parentId: j['parent_id'] as String?,
      );
}
