// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Security incidents and containment.
///
/// The desk proposes containment; approval is a separate gated call so the
/// proposer never approves their own action (`serv8-secops` DESIGN §2, and
/// `S8-SEC-*` in the backlog). This page therefore offers "Propose
/// containment" and never "Apply".
library;

import 'package:flutter/material.dart';

import '../app_context.dart';
import '../desk_client.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/states.dart';

/// The containment kinds the service declares.
const _containmentKinds = <String>[
  'isolate_endpoint',
  'revoke_token',
  'disable_account',
];

class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  late Future<List<SecurityCase>> _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future = DeskScope.of(context).client!.listSecurityCases();
  }

  void _reload() {
    setState(() {
      _future = DeskScope.of(context).client!.listSecurityCases();
    });
  }

  Future<void> _propose(SecurityCase c) async {
    final input = await showDialog<_Containment>(
      context: context,
      builder: (_) => _ContainmentDialog(caseRef: c),
    );
    if (input == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await DeskScope.of(context).client!.proposeContainment(
            c.id,
            kind: input.kind,
            target: input.target,
          );
      messenger.showSnackBar(const SnackBar(
        content: Text('Containment proposed - now awaiting approval.'),
      ));
      _reload();
    } on DeskApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Proposal failed: ${e.operatorMessage}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Security incidents',
          subtitle: 'Containment is proposed here and approved elsewhere. The '
              'proposer never approves their own action.',
          action: IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
          ),
        ),
        AsyncView<List<SecurityCase>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (c) => c.isEmpty,
          emptyHint: 'No security incidents.',
          builder: (context, cases) => Panel(
            title: 'Cases (${cases.length})',
            child: Column(
              children: [
                for (final c in cases)
                  _CaseRow(caseRef: c, onPropose: () => _propose(c)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CaseRow extends StatelessWidget {
  const _CaseRow({required this.caseRef, required this.onPropose});
  final SecurityCase caseRef;
  final VoidCallback onPropose;

  @override
  Widget build(BuildContext context) {
    final severityColor = switch (caseRef.severity) {
      'critical' => Sentin8Colors.error,
      'high' => Sentin8Colors.warning,
      'medium' => serv8Accent,
      _ => Sentin8Colors.textSecondary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Sentin8Spacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, size: 16, color: severityColor),
          const SizedBox(width: Sentin8Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caseRef.title, style: Sentin8Text.bodyMedium),
                Text(
                  'severity ${caseRef.severity}'
                  '${caseRef.analystSub == null ? ' · unassigned' : ' · ${caseRef.analystSub}'}'
                  '${caseRef.verdict == null ? '' : ' · ${caseRef.verdict}'}',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ],
            ),
          ),
          StateChip(caseRef.state),
          const SizedBox(width: Sentin8Spacing.sm),
          OutlinedButton(
            onPressed: onPropose,
            child: const Text('Propose containment'),
          ),
        ],
      ),
    );
  }
}

class _Containment {
  const _Containment({required this.kind, required this.target});
  final String kind;
  final Map<String, dynamic> target;
}

class _ContainmentDialog extends StatefulWidget {
  const _ContainmentDialog({required this.caseRef});
  final SecurityCase caseRef;

  @override
  State<_ContainmentDialog> createState() => _ContainmentDialogState();
}

class _ContainmentDialogState extends State<_ContainmentDialog> {
  String _kind = _containmentKinds.first;
  final _target = TextEditingController();

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Propose containment'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _kind,
              decoration: const InputDecoration(labelText: 'Containment kind'),
              items: [
                for (final k in _containmentKinds)
                  DropdownMenuItem(value: k, child: Text(humanise(k))),
              ],
              onChanged: (v) =>
                  setState(() => _kind = v ?? _containmentKinds.first),
            ),
            const SizedBox(height: Sentin8Spacing.md),
            TextField(
              controller: _target,
              decoration: const InputDecoration(
                labelText: 'Target identifier',
                helperText: 'An endpoint, token, or account reference.',
              ),
            ),
            const SizedBox(height: Sentin8Spacing.sm),
            Text(
              'This records a proposal. A human approver decides before '
              'anything is contained.',
              style: Sentin8Text.labelSmall
                  .copyWith(color: Sentin8Colors.textSecondary),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final t = _target.text.trim();
            if (t.isEmpty) return;
            Navigator.of(context).pop(_Containment(
              kind: _kind,
              target: {'ref': t},
            ));
          },
          child: const Text('Propose'),
        ),
      ],
    );
  }
}
