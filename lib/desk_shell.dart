// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The staff workbench shell.
///
/// One nav entry per record family the desk works. The nav is deliberately
/// flat: an operator mid-incident should not be hunting a submenu, and every
/// service the desk reads already declares its own admin page, so nesting here
/// would duplicate a hierarchy the platform owns.
library;

import 'package:flutter/material.dart';
import 'package:sentin8/sentin8.dart';

import 'app_context.dart';
import 'screens/tickets_page.dart';
import 'screens/major_incidents_page.dart';
import 'screens/problems_page.dart';
import 'screens/estate_page.dart';
import 'screens/changes_page.dart';
import 'screens/security_page.dart';
import 'theme.dart';

/// One destination in the desk sidebar.
class DeskDestination {
  const DeskDestination({
    required this.route,
    required this.label,
    required this.icon,
    required this.builder,
  });

  final String route;
  final String label;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Every destination, in the order an operator opens them.
final List<DeskDestination> deskDestinations = [
  DeskDestination(
    route: 'tickets',
    label: 'Tickets',
    icon: Icons.confirmation_number_outlined,
    builder: (_) => const TicketsPage(),
  ),
  DeskDestination(
    route: 'major-incidents',
    label: 'Major incidents',
    icon: Icons.crisis_alert_outlined,
    builder: (_) => const MajorIncidentsPage(),
  ),
  DeskDestination(
    route: 'problems',
    label: 'Problems & KEDB',
    icon: Icons.troubleshoot_outlined,
    builder: (_) => const ProblemsPage(),
  ),
  DeskDestination(
    route: 'estate',
    label: 'Estate',
    icon: Icons.hub_outlined,
    builder: (_) => const EstatePage(),
  ),
  DeskDestination(
    route: 'changes',
    label: 'Changes',
    icon: Icons.alt_route_outlined,
    builder: (_) => const ChangesPage(),
  ),
  DeskDestination(
    route: 'security',
    label: 'Security',
    icon: Icons.shield_outlined,
    builder: (_) => const SecurityPage(),
  ),
];

/// The signed-in desk: a sidebar over the selected destination.
class DeskShell extends StatefulWidget {
  const DeskShell({super.key});

  @override
  State<DeskShell> createState() => _DeskShellState();
}

class _DeskShellState extends State<DeskShell> {
  String _route = deskDestinations.first.route;

  @override
  Widget build(BuildContext context) {
    final ctx = DeskScope.of(context);
    final destination = deskDestinations.firstWhere(
      (d) => d.route == _route,
      orElse: () => deskDestinations.first,
    );

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Sidebar(
            current: _route,
            onSelect: (r) => setState(() => _route = r),
          ),
          Expanded(
            child: Container(
              color: Sentin8Colors.background,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(Sentin8Spacing.xl),
                  child: KeyedSubtree(
                    key: ValueKey(destination.route),
                    child: destination.builder(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      // The user menu is a persistent affordance; a sign-out that needs a
      // scroll is a sign-out an operator forgets.
      bottomNavigationBar: _BottomBar(user: ctx.user, onSignOut: ctx.signOut),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.current, required this.onSelect});

  final String current;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final ctx = DeskScope.of(context);
    return Container(
      width: 248,
      decoration: const BoxDecoration(
        color: Sentin8Colors.surface,
        border: Border(right: BorderSide(color: Sentin8Colors.border)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Sentin8Spacing.lg,
                Sentin8Spacing.lg,
                Sentin8Spacing.lg,
                Sentin8Spacing.md,
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: serv8Accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'S8',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: Sentin8Spacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Serv8:Desk',
                            style: Sentin8Text.bodyMedium
                                .copyWith(fontWeight: FontWeight.w700)),
                        Text(
                          ctx.runtime.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: Sentin8Text.labelSmall.copyWith(
                            color: Sentin8Colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Sentin8Colors.border),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  vertical: Sentin8Spacing.sm,
                ),
                children: [
                  for (final d in deskDestinations)
                    NavItem(
                      icon: d.icon,
                      label: d.label,
                      route: d.route,
                      current: current,
                      onTap: onSelect,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.user, required this.onSignOut});

  final AppUser? user;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: const BoxDecoration(
        color: Sentin8Colors.surface,
        border: Border(top: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          const SizedBox(width: Sentin8Spacing.lg),
          Text(
            user?.email.isNotEmpty == true ? user!.email : 'signed in',
            style: Sentin8Text.labelSmall
                .copyWith(color: Sentin8Colors.textSecondary),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onSignOut,
            icon: const Icon(Icons.logout, size: 16),
            label: const Text('Sign out'),
          ),
          const SizedBox(width: Sentin8Spacing.sm),
        ],
      ),
    );
  }
}
