// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The configuration-item estate: the register, drift, and blast radius.
///
/// Blast radius is the desk's risk question - "if this CI fails, what else
/// fails?" - and the answer carries its own honesty flags (`stale`,
/// `truncated`, `is_complete`, `is_split`) so a reviewer can tell a complete
/// answer from a bounded one (serv8-cmdb DESIGN; OSS research item 8).
library;

import 'package:flutter/material.dart';

import '../app_context.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/states.dart';

/// The CI classes the service declares (`cmdb::CiClass`).
const _ciClasses = <String>[
  'server',
  'application',
  'api',
  'database',
  'network',
  'service',
];

class EstatePage extends StatefulWidget {
  const EstatePage({super.key});

  @override
  State<EstatePage> createState() => _EstatePageState();
}

class _EstatePageState extends State<EstatePage> {
  late Future<List<Ci>> _cis;
  late Future<List<DriftFinding>> _drift;
  String? _classFilter;
  String? _blastRoot;
  Future<BlastRadius>? _blast;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() {
    final client = DeskScope.of(context).client!;
    _cis = client.listCis(className: _classFilter);
    _drift = client.listDrift();
  }

  void _computeBlast(String ciId) {
    setState(() {
      _blastRoot = ciId;
      _blast = DeskScope.of(context).client!.blastRadius(ciId, depth: 4);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Estate',
          subtitle: 'Typed configuration items and their dependency graph. '
              'Blast radius carries its own completeness flags.',
          action: IconButton(
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: AsyncView<List<Ci>>(
                future: _cis,
                onRetry: () => setState(_reload),
                isEmpty: (c) => c.isEmpty,
                emptyHint: 'No configuration items recorded.',
                builder: (context, cis) => Panel(
                  title: 'Configuration items (${cis.length})',
                  trailing: DropdownButton<String?>(
                    value: _classFilter,
                    underline: const SizedBox.shrink(),
                    hint: const Text('All classes'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All classes'),
                      ),
                      for (final c in _ciClasses)
                        DropdownMenuItem<String?>(value: c, child: Text(c)),
                    ],
                    onChanged: (v) => setState(() {
                      _classFilter = v;
                      _reload();
                    }),
                  ),
                  child: Column(
                    children: [
                      for (final ci in cis)
                        _CiRow(
                          ci: ci,
                          selected: ci.id == _blastRoot,
                          onBlast: () => _computeBlast(ci.id),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: Sentin8Spacing.lg),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Panel(
                    title: 'Blast radius',
                    child: _blast == null
                        ? const EmptyState(
                            hint: 'Pick a CI to compute its blast radius.',
                            icon: Icons.account_tree_outlined,
                          )
                        : FutureBuilder<BlastRadius>(
                            future: _blast,
                            builder: (context, snap) {
                              if (!snap.hasData) {
                                if (snap.hasError) {
                                  return ErrorState(
                                    title: 'Could not compute',
                                    detail: '${snap.error}',
                                    onRetry: () =>
                                        _computeBlast(_blastRoot!),
                                  );
                                }
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(
                                        Sentin8Spacing.lg),
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.5),
                                  ),
                                );
                              }
                              return _BlastResult(result: snap.data!);
                            },
                          ),
                  ),
                  const SizedBox(height: Sentin8Spacing.lg),
                  AsyncView<List<DriftFinding>>(
                    future: _drift,
                    onRetry: () => setState(_reload),
                    isEmpty: (d) => d.isEmpty,
                    emptyHint: 'No open drift findings.',
                    builder: (context, rows) => Panel(
                      title: 'Drift (${rows.length})',
                      child: Column(
                        children: [
                          for (final d in rows) _DriftRow(finding: d),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CiRow extends StatelessWidget {
  const _CiRow({
    required this.ci,
    required this.selected,
    required this.onBlast,
  });

  final Ci ci;
  final bool selected;
  final VoidCallback onBlast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          Icon(
            _classIcon(ci.className),
            size: 16,
            color: Sentin8Colors.textSecondary,
          ),
          const SizedBox(width: Sentin8Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ci.name, style: Sentin8Text.bodyMedium),
                Text(
                  '${ci.className} · rev ${ci.revision}'
                  '${ci.passThrough ? ' · pass-through' : ''}',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ],
            ),
          ),
          StateChip(ci.lifecycle),
          const SizedBox(width: Sentin8Spacing.sm),
          TextButton(
            onPressed: onBlast,
            child: Text(selected ? 'Recompute' : 'Blast radius'),
          ),
        ],
      ),
    );
  }
}

IconData _classIcon(String className) => switch (className) {
      'server' => Icons.dns_outlined,
      'application' => Icons.apps_outlined,
      'api' => Icons.api_outlined,
      'database' => Icons.storage_outlined,
      'network' => Icons.router_outlined,
      'service' => Icons.miscellaneous_services_outlined,
      _ => Icons.device_unknown_outlined,
    };

class _BlastResult extends StatelessWidget {
  const _BlastResult({required this.result});
  final BlastRadius result;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Sentin8Spacing.sm,
          runSpacing: Sentin8Spacing.xs,
          children: [
            _Flag(
              label: result.stale ? 'stale' : 'current',
              ok: !result.stale,
            ),
            _Flag(
              label: result.isComplete ? 'complete' : 'incomplete',
              ok: result.isComplete,
            ),
            if (result.isSplit) const _Flag(label: 'split', ok: false),
            if (result.truncated) const _Flag(label: 'truncated', ok: false),
          ],
        ),
        const SizedBox(height: Sentin8Spacing.sm),
        KeyValue('Root', result.rootCi, mono: true),
        KeyValue('Affected', '${result.affected.length}'),
        KeyValue('Depth', '${result.maxDepth}'),
        KeyValue(
          'Revision',
          '${result.cmdbRevision} / current ${result.currentRevision}',
        ),
        const SizedBox(height: Sentin8Spacing.sm),
        if (result.affected.isEmpty)
          Text(
            'Nothing downstream.',
            style: Sentin8Text.bodyMedium
                .copyWith(color: Sentin8Colors.textSecondary),
          )
        else
          for (final id in result.affected)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(id,
                  style: Sentin8Text.labelSmall.copyWith(
                    fontFamily: 'monospace',
                  )),
            ),
      ],
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag({required this.label, required this.ok});
  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? Sentin8Colors.success : Sentin8Colors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Sentin8Spacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(label,
          style: Sentin8Text.labelSmall
              .copyWith(color: color, fontWeight: FontWeight.w600)),
    );
  }
}

class _DriftRow extends StatelessWidget {
  const _DriftRow({required this.finding});
  final DriftFinding finding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Sentin8Spacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${humanise(finding.kind)} drift',
                    style: Sentin8Text.bodyMedium),
              ),
              Text(ageOf(finding.createdAt),
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary)),
            ],
          ),
          if (finding.detail.isNotEmpty)
            Text(finding.detail,
                style: Sentin8Text.labelSmall
                    .copyWith(color: Sentin8Colors.textSecondary)),
        ],
      ),
    );
  }
}
