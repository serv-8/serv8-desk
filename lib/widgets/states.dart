// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The four states every read renders, and nothing else.
///
/// A desk that shows a blank page when a fetch fails teaches an operator to
/// distrust the page. So loading, empty, refused and failed each get their own
/// rendering, and a refusal names the scope that would fix it
/// (`serv8-desk/DESIGN.md` §6).
library;

import 'package:flutter/material.dart';

import '../desk_client.dart';
import '../theme.dart';

/// An async read rendered as one of its four states.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.future,
    required this.onRetry,
    required this.builder,
    this.isEmpty,
    this.emptyHint,
    this.loadingLabel = 'Loading',
  });

  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(BuildContext, T) builder;
  final bool Function(T)? isEmpty;
  final String? emptyHint;
  final String loadingLabel;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return _Loading(label: loadingLabel);
        }
        if (snap.hasError) {
          final err = snap.error;
          if (err is DeskApiException) {
            return ErrorState(
              title: err.isForbidden ? 'Not permitted' : 'Could not load',
              detail: err.operatorMessage,
              onRetry: err.isForbidden ? null : onRetry,
            );
          }
          return ErrorState(
            title: 'Could not load',
            detail: '$err',
            onRetry: onRetry,
          );
        }
        final data = snap.data;
        if (data == null) {
          return EmptyState(hint: emptyHint ?? 'Nothing to show yet.');
        }
        if (isEmpty != null && isEmpty!(data)) {
          return EmptyState(hint: emptyHint ?? 'Nothing to show yet.');
        }
        return builder(context, data);
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          const SizedBox(height: Sentin8Spacing.md),
          Text(label, style: Sentin8Text.labelSmall),
        ],
      ),
    );
  }
}

/// No records - not an error.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.hint, this.icon = Icons.inbox});
  final String hint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Sentin8Spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: Sentin8Colors.textSecondary),
            const SizedBox(height: Sentin8Spacing.md),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: Sentin8Text.bodyMedium
                  .copyWith(color: Sentin8Colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// A failure the operator can retry, or cannot - `onRetry == null` means the
/// failure is a permission, not a hiccup, and retrying would lie.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    required this.detail,
    this.onRetry,
  });

  final String title;
  final String detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Sentin8Spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              onRetry == null ? Icons.lock_outline : Icons.error_outline,
              size: 40,
              color: Sentin8Colors.error,
            ),
            const SizedBox(height: Sentin8Spacing.md),
            Text(title, style: Sentin8Text.headlineMedium),
            const SizedBox(height: Sentin8Spacing.sm),
            SizedBox(
              width: 420,
              child: Text(
                detail,
                textAlign: TextAlign.center,
                style: Sentin8Text.bodyMedium
                    .copyWith(color: Sentin8Colors.textSecondary),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: Sentin8Spacing.lg),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A page heading with an optional action.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Sentin8Spacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Sentin8Text.headlineLarge),
                if (subtitle != null) ...[
                  const SizedBox(height: Sentin8Spacing.xs),
                  Text(
                    subtitle!,
                    style: Sentin8Text.bodyMedium
                        .copyWith(color: Sentin8Colors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// A state badge coloured by what the operator does next.
class StateChip extends StatelessWidget {
  const StateChip(this.state, {super.key});

  final String state;

  @override
  Widget build(BuildContext context) {
    final color = stateColor(state);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Sentin8Spacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        humanise(state),
        style: Sentin8Text.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// A label/value row used in detail panes.
class KeyValue extends StatelessWidget {
  const KeyValue(this.label, this.value, {super.key, this.mono = false});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 168,
            child: Text(
              label,
              style: Sentin8Text.labelSmall
                  .copyWith(color: Sentin8Colors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: mono
                  ? Sentin8Text.bodyMedium.copyWith(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    )
                  : Sentin8Text.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// A card that wraps a table or a list with the platform's panel styling.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.title, this.trailing});

  final Widget child;
  final String? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Sentin8Spacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title!, style: Sentin8Text.headlineMedium),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// A compact metric tile for the ops-style boards.
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.color,
    this.icon,
  });

  final String label;
  final String value;
  final String? caption;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? Sentin8Colors.primary;
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: tone),
                const SizedBox(width: Sentin8Spacing.xs),
              ],
              Expanded(
                child: Text(
                  label,
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: Sentin8Spacing.sm),
          Text(
            value,
            style: Sentin8Text.headlineLarge.copyWith(color: tone),
          ),
          if (caption != null) ...[
            const SizedBox(height: Sentin8Spacing.xs),
            Text(
              caption!,
              style: Sentin8Text.labelSmall
                  .copyWith(color: Sentin8Colors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
