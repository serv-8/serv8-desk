// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Serv8:Desk theme - a re-export of the Sentin8 design system.
///
/// The desk does not own colours. Every value comes from `sentin8`, so a
/// tenant's branding resolution and the WCAG floor are the platform's job and
/// cannot drift per app (sentin8-flutter README §2).
library;

export 'package:sentin8/sentin8.dart'
    show
        Sentin8Colors,
        Sentin8ColorsDark,
        Sentin8Spacing,
        Sentin8Text,
        GlassPanel,
        sentin8Theme,
        sentin8DarkTheme,
        sentin8ThemeForContext,
        sentin8DarkThemeForContext;

import 'package:flutter/material.dart';
import 'package:sentin8/sentin8.dart';

/// The serv8 accent (`site.json` `accent`) used when a tenant sets none.
const serv8Accent = Color(0xFF3D7EA6);

/// A small tonal chip colour for a ticket/record state.
///
/// States are grouped by what an operator does next, not by name: a state that
/// needs the desk to act is warm, a state that is waiting on someone else is
/// neutral, and a state that is finished is cool. Two states that look alike to
/// a reader should not get different colours for cosmetic reasons.
Color stateColor(String state) {
  switch (state) {
    case 'new':
    case 'draft':
    case 'open':
      return Sentin8Colors.primary;
    case 'triaged':
    case 'assessed':
    case 'confirmed':
    case 'approved':
    case 'scheduled':
      return serv8Accent;
    case 'in_progress':
    case 'implementing':
    case 'verifying':
    case 'cab_review':
    case 'submitted':
      return Sentin8Colors.warning;
    case 'awaiting_customer':
    case 'pending_change':
    case 'awaiting_approval':
      return Sentin8Colors.textSecondary;
    case 'resolved':
    case 'completed':
    case 'closed':
      return Sentin8Colors.success;
    case 'rejected':
    case 'rolled_back':
      return Sentin8Colors.error;
    default:
      return Sentin8Colors.textSecondary;
  }
}

/// Whether a state is terminal for the record it belongs to.
bool isTerminalState(String state) =>
    state == 'closed' || state == 'completed' || state == 'rejected';

/// Humanise a wire enum (`awaiting_customer` → `awaiting customer`).
String humanise(String wire) =>
    wire.isEmpty ? '—' : wire.replaceAll('_', ' ');

/// Format an instant as a compact relative age (`3h`, `2d`).
String ageOf(DateTime? at, {DateTime? now}) {
  if (at == null) return '—';
  final delta = (now ?? DateTime.now().toUtc()).difference(at.toUtc());
  if (delta.isNegative) return 'now';
  if (delta.inMinutes < 60) return '${delta.inMinutes}m';
  if (delta.inHours < 24) return '${delta.inHours}h';
  return '${delta.inDays}d';
}
