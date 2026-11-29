// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The change queue.
///
/// The desk creates and reviews changes; the CAB decision itself is a gate, so
/// it lives in Serv8:Approvals rather than here. What this page shows is the
/// assessment state - risk level and whether the blast radius the assessment
/// used is still the current CMDB revision (`radius_stale`).
library;

import 'package:flutter/material.dart';
import 'package:sentin8/sentin8.dart';

import '../app_context.dart';
import '../desk_client.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/states.dart';

const _changeTypes = <String>['standard', 'normal', 'emergency'];

Color _riskTone(String? risk) => switch (risk) {
      'high' => Sentin8Colors.error,
      'medium' => Sentin8Colors.warning,
      'low' => Sentin8Colors.success,
      _ => Sentin8Colors.textSecondary,
    };

class ChangesPage extends StatefulWidget {
  const ChangesPage({super.key});

  @override
  State<ChangesPage> createState() => _ChangesPageState();
}

class _ChangesPageState extends State<ChangesPage> {
  late Future<List<Change>> _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future = DeskScope.of(context).client!.listChanges();
  }

  void _reload() {
    setState(() {
      _future = DeskScope.of(context).client!.listChanges();
    });
  }

  Future<void> _create() async {
    final input = await showDialog<_NewChange>(
      context: context,
      builder: (_) => const _NewChangeDialog(),
    );
    if (input == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await DeskScope.of(context).client!.createChange(
            changeType: input.changeType,
            title: input.title,
            implementationPlan: input.implementationPlan,
            rollbackPlan: input.rollbackPlan,
          );
      messenger.showSnackBar(const SnackBar(content: Text('Change created.')));
      _reload();
    } on DeskApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Create failed: ${e.operatorMessage}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Changes',
          subtitle: 'A deployment cannot exist without an approved change. A '
              'stale blast radius is refused at assessment.',
          action: Row(
            children: [
              IconButton(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                tooltip: 'Reload',
              ),
              const SizedBox(width: Sentin8Spacing.xs),
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New change'),
              ),
            ],
          ),
        ),
        AsyncView<List<Change>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (c) => c.isEmpty,
          emptyHint: 'No changes recorded.',
          builder: (context, changes) => Panel(
            title: 'Change records (${changes.length})',
            child: Column(
              children: [for (final c in changes) _ChangeRow(change: c)],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow({required this.change});
  final Change change;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Sentin8Spacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Sentin8Colors.surfaceDark,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Sentin8Colors.border),
            ),
            child: Text(change.changeType,
                style: Sentin8Text.labelSmall.copyWith(fontSize: 10)),
          ),
          const SizedBox(width: Sentin8Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(change.title, style: Sentin8Text.bodyMedium),
                Text(
                  'risk ${change.riskLevel ?? 'not assessed'}'
                  '${change.radiusRevision == null ? '' : ' · radius rev ${change.radiusRevision}'}',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: _riskTone(change.riskLevel)),
                ),
              ],
            ),
          ),
          if (change.radiusStale)
            const Padding(
              padding: EdgeInsets.only(right: Sentin8Spacing.sm),
              child: Tooltip(
                message: 'The CMDB changed since this was assessed; re-assess '
                    'before approval.',
                child: Icon(Icons.warning_amber_outlined,
                    size: 16, color: Sentin8Colors.warning),
              ),
            ),
          StateChip(change.state),
        ],
      ),
    );
  }
}

class _NewChange {
  const _NewChange({
    required this.changeType,
    required this.title,
    this.implementationPlan,
    this.rollbackPlan,
  });
  final String changeType;
  final String title;
  final String? implementationPlan;
  final String? rollbackPlan;
}

class _NewChangeDialog extends StatefulWidget {
  const _NewChangeDialog();

  @override
  State<_NewChangeDialog> createState() => _NewChangeDialogState();
}

class _NewChangeDialogState extends State<_NewChangeDialog> {
  String _type = 'normal';
  final _title = TextEditingController();
  final _plan = TextEditingController();
  final _rollback = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    _plan.dispose();
    _rollback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New change'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Change type'),
                items: [
                  for (final t in _changeTypes)
                    DropdownMenuItem(value: t, child: Text(t)),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'normal'),
              ),
              const SizedBox(height: Sentin8Spacing.md),
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: Sentin8Spacing.md),
              TextField(
                controller: _plan,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Implementation plan'),
              ),
              const SizedBox(height: Sentin8Spacing.md),
              TextField(
                controller: _rollback,
                maxLines: 3,
                decoration:
                    const InputDecoration(labelText: 'Rollback plan'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_title.text.trim().isEmpty) return;
            Navigator.of(context).pop(_NewChange(
              changeType: _type,
              title: _title.text.trim(),
              implementationPlan: _plan.text.trim().isEmpty
                  ? null
                  : _plan.text.trim(),
              rollbackPlan:
                  _rollback.text.trim().isEmpty ? null : _rollback.text.trim(),
            ));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
