// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The ticket queue and the triage pane.
///
/// The queue is ordered by the service (`next_escalation_at` first), not by the
/// client, so a ticket that will breach soonest is at the top even after a
/// filter change. The desk's own job on this page is triage: classification,
/// commitment resolution (done by the service), and the first routing decision.
library;

import 'package:flutter/material.dart';

import '../app_context.dart';
import '../desk_client.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/states.dart';

/// States an operator filters the queue by. `all` is the absence of a filter.
const _filters = <String, String?>{
  'All open': null,
  'New': 'new',
  'Triaged': 'triaged',
  'In progress': 'in_progress',
  'Awaiting customer': 'awaiting_customer',
  'Awaiting approval': 'awaiting_approval',
  'Resolved': 'resolved',
};

class TicketsPage extends StatefulWidget {
  const TicketsPage({super.key});

  @override
  State<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends State<TicketsPage> {
  String _filter = _filters.keys.first;
  String? _selectedId;
  late Future<List<Ticket>> _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future = _load();
  }

  Future<List<Ticket>> _load() {
    final client = DeskScope.of(context).client!;
    return client.listTickets(state: _filters[_filter]);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Tickets',
          subtitle: 'Ordered by the next clock. Triage decides the routing and '
              'the commitment.',
          action: IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
          ),
        ),
        Wrap(
          spacing: Sentin8Spacing.sm,
          children: [
            for (final label in _filters.keys)
              ChoiceChip(
                label: Text(label),
                selected: _filter == label,
                onSelected: (_) {
                  setState(() {
                    _filter = label;
                    _selectedId = null;
                    _future = _load();
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: Sentin8Spacing.lg),
        AsyncView<List<Ticket>>(
          future: _future,
          onRetry: _reload,
          isEmpty: (t) => t.isEmpty,
          emptyHint: 'No tickets in this filter.',
          builder: (context, tickets) {
            final selected = _selectedId == null
                ? null
                : tickets.where((t) => t.id == _selectedId).firstOrNull;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Panel(
                    title: 'Queue (${tickets.length})',
                    child: Column(
                      children: [
                        for (final t in tickets)
                          _TicketRow(
                            ticket: t,
                            selected: t.id == _selectedId,
                            onTap: () => setState(() => _selectedId = t.id),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: Sentin8Spacing.lg),
                Expanded(
                  flex: 2,
                  child: selected == null
                      ? const Panel(
                          title: 'Ticket',
                          child: EmptyState(
                            hint: 'Select a ticket to triage it.',
                            icon: Icons.touch_app_outlined,
                          ),
                        )
                      : TicketDetailPane(
                          ticket: selected,
                          onChanged: _reload,
                        ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({
    required this.ticket,
    required this.selected,
    required this.onTap,
  });

  final Ticket ticket;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Sentin8Spacing.sm,
          vertical: Sentin8Spacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? Sentin8Colors.primary.withValues(alpha: 0.06)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            _PriorityPip(priority: ticket.priority),
            const SizedBox(width: Sentin8Spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ticket.title.isEmpty ? '(no subject)' : ticket.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Sentin8Text.bodyMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${humanise(ticket.ticketType)} · '
                    '${ticket.channel} · opened ${ageOf(ticket.openedAt)} ago',
                    style: Sentin8Text.labelSmall
                        .copyWith(color: Sentin8Colors.textSecondary),
                  ),
                ],
              ),
            ),
            if (ticket.breached)
              const Padding(
                padding: EdgeInsets.only(right: Sentin8Spacing.xs),
                child: Tooltip(
                  message: 'A promise was missed',
                  child: Icon(
                    Icons.timer_off_outlined,
                    size: 16,
                    color: Sentin8Colors.error,
                  ),
                ),
              ),
            if (ticket.clockPaused)
              const Padding(
                padding: EdgeInsets.only(right: Sentin8Spacing.xs),
                child: Tooltip(
                  message: 'Clock paused, waiting on the customer',
                  child: Icon(
                    Icons.pause_circle_outline,
                    size: 16,
                    color: Sentin8Colors.textSecondary,
                  ),
                ),
              ),
            StateChip(ticket.state),
          ],
        ),
      ),
    );
  }
}

/// Priority as a coloured pip. A lower number is more urgent, so the pip's
/// colour runs warm for P1 and cool for P4 - the same direction an operator
/// already reads on a queue board.
class _PriorityPip extends StatelessWidget {
  const _PriorityPip({required this.priority});
  final int? priority;

  @override
  Widget build(BuildContext context) {
    if (priority == null) {
      return const Tooltip(
        message: 'Not yet prioritised',
        child: Icon(Icons.remove, size: 16, color: Sentin8Colors.textSecondary),
      );
    }
    final color = switch (priority) {
      1 => Sentin8Colors.error,
      2 => Sentin8Colors.warning,
      3 => serv8Accent,
      _ => Sentin8Colors.textSecondary,
    };
    return Tooltip(
      message: 'Priority $priority',
      child: Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(
          'P$priority',
          style: Sentin8Text.labelSmall.copyWith(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// The right-hand pane: the record, its clocks, the thread, and the actions
/// this ticket's state permits. Actions are rendered from the state, not from
/// the operator's role, because a permitted-looking button that the service
/// refuses is worse than no button.
class TicketDetailPane extends StatefulWidget {
  const TicketDetailPane({
    super.key,
    required this.ticket,
    required this.onChanged,
  });

  final Ticket ticket;
  final VoidCallback onChanged;

  @override
  State<TicketDetailPane> createState() => _TicketDetailPaneState();
}

class _TicketDetailPaneState extends State<TicketDetailPane> {
  late Future<List<TicketMessage>> _messages;
  String? _busyAction;

  @override
  void initState() {
    super.initState();
    _messages = _loadMessages();
  }

  @override
  void didUpdateWidget(TicketDetailPane old) {
    super.didUpdateWidget(old);
    if (old.ticket.id != widget.ticket.id) {
      _messages = _loadMessages();
    }
  }

  Future<List<TicketMessage>> _loadMessages() =>
      DeskScope.of(context).client!.listMessages(widget.ticket.id);

  Future<void> _run(String label, Future<void> Function() action) async {
    setState(() => _busyAction = label);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      widget.onChanged();
    } on DeskApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('$label failed: ${e.operatorMessage}')),
      );
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    return Panel(
      title: 'Ticket',
      trailing: StateChip(t.state),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.title.isEmpty ? '(no subject)' : t.title,
            style: Sentin8Text.bodyLarge.copyWith(fontWeight: FontWeight.w600),
          ),
          if (t.body.isNotEmpty) ...[
            const SizedBox(height: Sentin8Spacing.sm),
            Text(t.body, style: Sentin8Text.bodyMedium),
          ],
          const SizedBox(height: Sentin8Spacing.md),
          KeyValue('Ticket', t.id, mono: true),
          KeyValue('Type', humanise(t.ticketType)),
          KeyValue('Requester', t.requesterSub, mono: true),
          KeyValue('Channel', humanise(t.channel)),
          KeyValue('Priority', t.priority == null ? 'unset' : 'P${t.priority}'),
          KeyValue('Commitment', t.serviceLevelId ?? 'unresolved', mono: true),
          KeyValue('Selection rule', t.commitmentRuleId ?? 'none', mono: true),
          KeyValue('Next escalation', t.nextEscalationAt?.toIso8601String() ?? '—'),
          KeyValue(
            'Clock',
            t.clockPaused
                ? 'paused (${t.pendingTotalMinutes}m pending)'
                : 'running',
          ),
          KeyValue(
            'Promises',
            _promiseSummary(t),
          ),
          const SizedBox(height: Sentin8Spacing.md),
          _Actions(
            ticket: t,
            busy: _busyAction,
            onTriage: _openTriage,
            onTransition: (to) => _run(
              'Move to ${humanise(to)}',
              () => DeskScope.of(context).client!.transition(t.id, to),
            ),
            onResolve: _openResolve,
          ),
          const SizedBox(height: Sentin8Spacing.lg),
          Text('Thread', style: Sentin8Text.bodyMedium.copyWith(
            fontWeight: FontWeight.w600,
          )),
          const SizedBox(height: Sentin8Spacing.sm),
          FutureBuilder<List<TicketMessage>>(
            future: _messages,
            builder: (context, snap) {
              if (!snap.hasData) {
                return Text(
                  snap.hasError ? 'Thread unavailable.' : 'Loading thread…',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                );
              }
              final rows = snap.data!;
              if (rows.isEmpty) {
                return Text(
                  'No messages yet.',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                );
              }
              return Column(
                children: [
                  for (final m in rows) _MessageRow(message: m),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _promiseSummary(Ticket t) {
    final parts = <String>[];
    if (t.ttoPassed) parts.add('response missed');
    if (t.ttuPassed) parts.add('update missed');
    if (t.ttrPassed) parts.add('resolution missed');
    return parts.isEmpty ? 'all met' : parts.join(', ');
  }

  Future<void> _openTriage() async {
    final result = await showDialog<_TriageInput>(
      context: context,
      builder: (_) => _TriageDialog(ticket: widget.ticket),
    );
    if (result == null || !mounted) return;
    final client = DeskScope.of(context).client!;
    await _run('Triage', () async {
      await client.triage(
            widget.ticket.id,
            ticketType: result.ticketType,
            priority: result.priority,
            itemId: result.itemId,
            urgency: result.urgency,
            impact: result.impact,
            assignedSub: result.assignedSub,
          );
    });
  }

  Future<void> _openResolve() async {
    final result = await showDialog<_ResolveInput>(
      context: context,
      builder: (_) => const _ResolveDialog(),
    );
    if (result == null || !mounted) return;
    final client = DeskScope.of(context).client!;
    final messenger = ScaffoldMessenger.of(context);
    await _run('Resolve', () async {
      final applied = await client.resolve(
            widget.ticket.id,
            resolutionCode: result.resolutionCode,
            confidenceBp: result.confidenceBp,
            idempotencyKey:
                'desk-${widget.ticket.id}-${DateTime.now().millisecondsSinceEpoch}',
          );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            applied
                ? 'Resolved.'
                : 'Parked for approval: the gate needs a human decision.',
          ),
        ),
      );
    });
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.ticket,
    required this.busy,
    required this.onTriage,
    required this.onTransition,
    required this.onResolve,
  });

  final Ticket ticket;
  final String? busy;
  final VoidCallback onTriage;
  final void Function(String to) onTransition;
  final VoidCallback onResolve;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    if (ticket.triageable) {
      children.add(FilledButton.icon(
        onPressed: busy == null ? onTriage : null,
        icon: const Icon(Icons.rule, size: 16),
        label: const Text('Triage'),
      ));
    }
    if (ticket.state == 'triaged') {
      children.add(OutlinedButton(
        onPressed: busy == null ? () => onTransition('in_progress') : null,
        child: const Text('Start work'),
      ));
    }
    if (ticket.state == 'in_progress') {
      children.add(OutlinedButton(
        onPressed: busy == null ? () => onTransition('awaiting_customer') : null,
        child: const Text('Wait on customer'),
      ));
      children.add(FilledButton.icon(
        onPressed: busy == null ? onResolve : null,
        icon: const Icon(Icons.check_circle_outline, size: 16),
        label: const Text('Resolve'),
      ));
    }
    if (ticket.state == 'awaiting_customer') {
      children.add(OutlinedButton(
        onPressed: busy == null ? () => onTransition('in_progress') : null,
        child: const Text('Resume'),
      ));
    }
    if (ticket.state == 'resolved') {
      children.add(FilledButton(
        onPressed: busy == null ? () => onTransition('closed') : null,
        child: const Text('Close'),
      ));
      children.add(OutlinedButton(
        onPressed: busy == null ? () => onTransition('in_progress') : null,
        child: const Text('Reopen'),
      ));
    }

    if (children.isEmpty) {
      return Text(
        'No action at this state.',
        style: Sentin8Text.labelSmall
            .copyWith(color: Sentin8Colors.textSecondary),
      );
    }

    return Wrap(spacing: Sentin8Spacing.sm, runSpacing: Sentin8Spacing.sm,
        children: children);
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.message});
  final TicketMessage message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: Sentin8Spacing.sm),
      padding: const EdgeInsets.all(Sentin8Spacing.sm),
      decoration: BoxDecoration(
        color: message.internal
            ? Sentin8Colors.warning.withValues(alpha: 0.06)
            : Sentin8Colors.surfaceDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Sentin8Colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                message.authorKind == 'agent' ? 'agent' : message.authorSub,
                style: Sentin8Text.labelSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Sentin8Colors.textSecondary,
                ),
              ),
              if (message.internal) ...[
                const SizedBox(width: Sentin8Spacing.xs),
                Text('internal',
                    style: Sentin8Text.labelSmall
                        .copyWith(color: Sentin8Colors.warning)),
              ],
              const Spacer(),
              Text(ageOf(message.at),
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary)),
            ],
          ),
          const SizedBox(height: 4),
          Text(message.body, style: Sentin8Text.bodyMedium),
        ],
      ),
    );
  }
}

class _TriageInput {
  const _TriageInput({
    this.ticketType,
    this.priority,
    this.itemId,
    this.urgency,
    this.impact,
    this.assignedSub,
  });
  final String? ticketType;
  final int? priority;
  final String? itemId;
  final String? urgency;
  final String? impact;
  final String? assignedSub;
}

class _TriageDialog extends StatefulWidget {
  const _TriageDialog({required this.ticket});
  final Ticket ticket;

  @override
  State<_TriageDialog> createState() => _TriageDialogState();
}

class _TriageDialogState extends State<_TriageDialog> {
  String _type = 'incident';
  int _priority = 3;
  String _urgency = 'medium';
  String _impact = 'medium';
  String? _itemId;
  final _assignee = TextEditingController();
  late Future<List<CatalogItem>> _items;

  @override
  void initState() {
    super.initState();
    _type = widget.ticket.ticketType.isEmpty ? 'incident' : widget.ticket.ticketType;
    _priority = widget.ticket.priority ?? 3;
    _items = DeskScope.of(context).client!.listCatalogItems();
  }

  @override
  void dispose() {
    _assignee.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Triage ticket'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: 'incident', child: Text('Incident')),
                  DropdownMenuItem(value: 'request', child: Text('Request')),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'incident'),
              ),
              const SizedBox(height: Sentin8Spacing.md),
              DropdownButtonFormField<int>(
                initialValue: _priority,
                decoration: const InputDecoration(labelText: 'Priority'),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('P1 - critical')),
                  DropdownMenuItem(value: 2, child: Text('P2 - high')),
                  DropdownMenuItem(value: 3, child: Text('P3 - normal')),
                  DropdownMenuItem(value: 4, child: Text('P4 - low')),
                ],
                onChanged: (v) => setState(() => _priority = v ?? 3),
              ),
              const SizedBox(height: Sentin8Spacing.md),
              FutureBuilder<List<CatalogItem>>(
                future: _items,
                builder: (context, snap) {
                  final items = snap.data ?? const <CatalogItem>[];
                  return DropdownButtonFormField<String?>(
                    initialValue: _itemId,
                    decoration: const InputDecoration(
                      labelText: 'Catalogue item (resolves the commitment)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Unclassified'),
                      ),
                      for (final i in items)
                        DropdownMenuItem<String?>(
                          value: i.id,
                          child: Text('${i.code} - ${i.name}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _itemId = v),
                  );
                },
              ),
              const SizedBox(height: Sentin8Spacing.md),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _urgency,
                      decoration: const InputDecoration(labelText: 'Urgency'),
                      items: const [
                        DropdownMenuItem(value: 'high', child: Text('High')),
                        DropdownMenuItem(value: 'medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                      ],
                      onChanged: (v) => setState(() => _urgency = v ?? 'medium'),
                    ),
                  ),
                  const SizedBox(width: Sentin8Spacing.md),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _impact,
                      decoration: const InputDecoration(labelText: 'Impact'),
                      items: const [
                        DropdownMenuItem(value: 'high', child: Text('High')),
                        DropdownMenuItem(value: 'medium', child: Text('Medium')),
                        DropdownMenuItem(value: 'low', child: Text('Low')),
                      ],
                      onChanged: (v) => setState(() => _impact = v ?? 'medium'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Sentin8Spacing.md),
              TextField(
                controller: _assignee,
                decoration: const InputDecoration(
                  labelText: 'Assign to (subject, optional)',
                ),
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
          onPressed: () => Navigator.of(context).pop(_TriageInput(
            ticketType: _type,
            priority: _priority,
            itemId: _itemId,
            urgency: _urgency,
            impact: _impact,
            assignedSub: _assignee.text.trim().isEmpty
                ? null
                : _assignee.text.trim(),
          )),
          child: const Text('Triage'),
        ),
      ],
    );
  }
}

class _ResolveInput {
  const _ResolveInput({required this.resolutionCode, this.confidenceBp});
  final String resolutionCode;
  final int? confidenceBp;
}

class _ResolveDialog extends StatefulWidget {
  const _ResolveDialog();

  @override
  State<_ResolveDialog> createState() => _ResolveDialogState();
}

class _ResolveDialogState extends State<_ResolveDialog> {
  final _code = TextEditingController(text: 'fixed');
  final _confidence = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    _confidence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Resolve ticket'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _code,
              decoration: const InputDecoration(
                labelText: 'Resolution code',
                helperText: 'e.g. fixed, workaround-applied, duplicate',
              ),
            ),
            const SizedBox(height: Sentin8Spacing.md),
            TextField(
              controller: _confidence,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Agent confidence (basis points, optional)',
                helperText: 'Left blank, a gated resolve parks for approval.',
              ),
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
          onPressed: () => Navigator.of(context).pop(_ResolveInput(
            resolutionCode: _code.text.trim().isEmpty
                ? 'fixed'
                : _code.text.trim(),
            confidenceBp: int.tryParse(_confidence.text.trim()),
          )),
          child: const Text('Resolve'),
        ),
      ],
    );
  }
}
