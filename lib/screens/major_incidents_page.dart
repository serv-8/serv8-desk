// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The major-incident board.
///
/// A major incident is a declaration, not a state a ticket drifts into: one
/// open declaration per service, aggregating the tickets it explains. This page
/// shows the open declarations and lets a manager declare one.
library;

import 'package:flutter/material.dart';
import 'package:sentin8/sentin8.dart';

import '../app_context.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/states.dart';

class MajorIncidentsPage extends StatefulWidget {
  const MajorIncidentsPage({super.key});

  @override
  State<MajorIncidentsPage> createState() => _MajorIncidentsPageState();
}

class _MajorIncidentsPageState extends State<MajorIncidentsPage> {
  late Future<List<MajorIncident>> _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future = DeskScope.of(context).client!.listMajorIncidents();
  }

  void _reload() {
    setState(() {
      _future = DeskScope.of(context).client!.listMajorIncidents();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Major incidents',
          subtitle: 'One open declaration per affected service. Aggregated '
              'tickets are declared, never inferred.',
          action: IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
          ),
        ),
        AsyncView<List<MajorIncident>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (m) => m.isEmpty,
          emptyHint: 'No open major incident.',
          builder: (context, rows) => Panel(
            title: 'Open declarations (${rows.length})',
            child: Column(
              children: [for (final m in rows) _MajorRow(incident: m)],
            ),
          ),
        ),
        const SizedBox(height: Sentin8Spacing.lg),
        const Panel(
          title: 'Declaration rules',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Rule(
                'One open declaration per service',
                'A second declaration for the same item is refused by the '
                    'service, so the board never shows two truths.',
              ),
              _Rule(
                'The declaration aggregates, it does not mutate',
                'Tickets are linked to the declaration; their own state machine '
                    'still runs, so resolving a member ticket is not the same act '
                    'as ending the major incident.',
              ),
              _Rule(
                'Status text is approved, never auto-published',
                'Customer-facing text passes an approval gate before it is sent.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MajorRow extends StatelessWidget {
  const _MajorRow({required this.incident});
  final MajorIncident incident;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Sentin8Spacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          const Icon(Icons.crisis_alert,
              size: 18, color: Sentin8Colors.error),
          const SizedBox(width: Sentin8Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(incident.title, style: Sentin8Text.bodyMedium),
                Text(
                  'service ${incident.itemId ?? '—'} · '
                  'war room ${incident.warRoomRef ?? 'not opened'}',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ],
            ),
          ),
          StateChip(incident.state),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule(this.title, this.detail);
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Sentin8Spacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline,
              size: 16, color: Sentin8Colors.success),
          const SizedBox(width: Sentin8Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: Sentin8Text.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600)),
                Text(
                  detail,
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
