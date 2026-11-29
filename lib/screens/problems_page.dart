// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Problems and the known-error database.
///
/// A problem is a root-cause investigation; a known error is a published
/// workaround a triager applies. The two are separate records on purpose, so a
/// workaround can ship before the cause is confirmed (serv8-problem README).
library;

import 'package:flutter/material.dart';

import '../app_context.dart';
import '../desk_client.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/states.dart';

class ProblemsPage extends StatefulWidget {
  const ProblemsPage({super.key});

  @override
  State<ProblemsPage> createState() => _ProblemsPageState();
}

class _ProblemsPageState extends State<ProblemsPage> {
  late Future<List<Problem>> _future;
  final _search = TextEditingController();
  KnownErrorLookup? _lookup;
  bool _searching = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future = DeskScope.of(context).client!.listProblems();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = DeskScope.of(context).client!.listProblems();
    });
  }

  Future<void> _lookupKedb() async {
    final text = _search.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final answer =
          await DeskScope.of(context).client!.lookupKnownErrors(text: text);
      if (mounted) setState(() => _lookup = answer);
    } on DeskApiException catch (e) {
      if (mounted) setState(() => _error = e.operatorMessage);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Problems & known errors',
          subtitle: 'Recurrence clusters into a problem only on an explicit '
              'decision. A published workaround is a known error.',
          action: IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
          ),
        ),
        Panel(
          title: 'KEDB lookup',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      onSubmitted: (_) => _lookupKedb(),
                      decoration: const InputDecoration(
                        hintText: 'Describe the symptom to find a workaround',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  const SizedBox(width: Sentin8Spacing.sm),
                  FilledButton(
                    onPressed: _searching ? null : _lookupKedb,
                    child: Text(_searching ? 'Searching…' : 'Search'),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: Sentin8Spacing.sm),
                Text(_error!,
                    style: Sentin8Text.labelSmall
                        .copyWith(color: Sentin8Colors.error)),
              ],
              if (_lookup != null) ...[
                const SizedBox(height: Sentin8Spacing.md),
                _LookupResult(answer: _lookup!),
              ],
            ],
          ),
        ),
        const SizedBox(height: Sentin8Spacing.lg),
        AsyncView<List<Problem>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (p) => p.isEmpty,
          emptyHint: 'No problem candidates.',
          builder: (context, problems) => Panel(
            title: 'Problems (${problems.length})',
            child: Column(
              children: [for (final p in problems) _ProblemRow(problem: p)],
            ),
          ),
        ),
      ],
    );
  }
}

class _LookupResult extends StatelessWidget {
  const _LookupResult({required this.answer});
  final KnownErrorLookup answer;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '${answer.candidates.length} candidate'
              '${answer.candidates.length == 1 ? '' : 's'} '
              'from ${answer.scanned} scanned',
              style: Sentin8Text.labelSmall
                  .copyWith(color: Sentin8Colors.textSecondary),
            ),
            if (answer.bounded) ...[
              const SizedBox(width: Sentin8Spacing.sm),
              const Tooltip(
                message: 'Searched a bounded window, not the whole corpus. '
                    '"No match" here means "nothing in the window matched".',
                child: Icon(Icons.filter_alt_outlined,
                    size: 14, color: Sentin8Colors.textSecondary),
              ),
            ],
          ],
        ),
        if (answer.degradedReason != null)
          Padding(
            padding: const EdgeInsets.only(top: Sentin8Spacing.xs),
            child: Text(
              'Degraded: ${answer.degradedReason}',
              style: Sentin8Text.labelSmall.copyWith(color: Sentin8Colors.warning),
            ),
          ),
        const SizedBox(height: Sentin8Spacing.sm),
        if (answer.candidates.isEmpty)
          Text(
            'No workaround matched.',
            style: Sentin8Text.bodyMedium
                .copyWith(color: Sentin8Colors.textSecondary),
          ),
        for (final c in answer.candidates)
          Container(
            margin: const EdgeInsets.only(bottom: Sentin8Spacing.sm),
            padding: const EdgeInsets.all(Sentin8Spacing.sm),
            decoration: BoxDecoration(
              color: Sentin8Colors.surfaceDark,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Sentin8Colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Known error ${c.knownErrorId}',
                          style: Sentin8Text.labelSmall.copyWith(
                            fontFamily: 'monospace',
                            color: Sentin8Colors.textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis),
                    ),
                    Text(
                      '${(c.similarity * 100).toStringAsFixed(0)}% match',
                      style: Sentin8Text.labelSmall
                          .copyWith(color: serv8Accent),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(c.workaround, style: Sentin8Text.bodyMedium),
              ],
            ),
          ),
      ],
    );
  }
}

class _ProblemRow extends StatelessWidget {
  const _ProblemRow({required this.problem});
  final Problem problem;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Sentin8Spacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(problem.title, style: Sentin8Text.bodyMedium),
                Text(
                  '${problem.occurrenceCount} occurrence'
                  '${problem.occurrenceCount == 1 ? '' : 's'}'
                  '${problem.rootCause == null ? ' · cause unconfirmed' : ' · cause recorded'}',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ],
            ),
          ),
          StateChip(problem.state),
        ],
      ),
    );
  }
}
