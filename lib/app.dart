// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Serv8:Desk root widget.
///
/// Bootstrap order, and each step fails closed:
///
/// 1. `fetchRuntimeContext` resolves the instance from the origin. An unknown
///    host is an error scaffold, never a guess.
/// 2. The BFF session is checked. Not signed in renders the SDK landing page.
/// 3. Only then is the typed client built, with the session's CSRF token.
///
/// A test can inject a fake transport, in which case steps 1 and 2 still run
/// against whatever the harness serves - the browser path is the only path.
library;

import 'package:flutter/material.dart';
import 'package:sentin8/sentin8.dart';

import 'bff_transport.dart';
import 'app_context.dart';
import 'desk_shell.dart';
import 'theme.dart';

class DeskApp extends StatefulWidget {
  /// Injected by tests; production leaves it null for the real BFF client.
  final TransportFactory? transport;

  /// Injected by tests to skip the network bootstrap.
  final AppRuntimeContext? runtimeOverride;

  /// Injected by tests to skip session resolution.
  final BffAuthProvider? authOverride;

  const DeskApp({
    super.key,
    this.transport,
    this.runtimeOverride,
    this.authOverride,
  });

  @override
  State<DeskApp> createState() => _DeskAppState();
}

class _DeskAppState extends State<DeskApp> {
  DeskContext? _ctx;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final runtime = widget.runtimeOverride ?? await fetchRuntimeContext(
        appBaseUrl: '',
        logPrefix: 'Desk',
      );
      final ctx = widget.authOverride != null
          ? DeskContext(
              runtime: runtime,
              auth: widget.authOverride!,
              transport: widget.transport,
            )
          : await createDeskContext(runtime, transport: widget.transport);
      if (!mounted) return;
      setState(() {
        _ctx = ctx;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _ctx?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return deskApp(
        title: 'Serv8:Desk',
        runtime: null,
        home: const _Booting(),
      );
    }
    if (_error != null) {
      return deskApp(
        title: 'Serv8:Desk',
        runtime: null,
        home: _BootstrapError(detail: _error!),
      );
    }

    final ctx = _ctx!;
    return DeskScope(
      context: ctx,
      child: AnimatedBuilder(
        animation: ctx,
        builder: (context, _) {
          return deskApp(
            title: 'Serv8:Desk',
            runtime: ctx.runtime,
            home: ctx.signedIn
                ? const DeskShell()
                : LandingPage(
                    runtimeContext: ctx.runtime,
                    auth: ctx.auth,
                    defaultIcon: Icons.support_agent,
                    welcomeText: 'Serv8:Desk',
                    descriptionText: 'Sign in to work the service desk.',
                  ),
          );
        },
      ),
    );
  }
}

class _Booting extends StatelessWidget {
  const _Booting();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Sentin8Colors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.support_agent, size: 44, color: serv8Accent),
            SizedBox(height: Sentin8Spacing.lg),
            Text('Starting Serv8:Desk…', style: Sentin8Text.headlineMedium),
            SizedBox(height: Sentin8Spacing.md),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _BootstrapError extends StatelessWidget {
  const _BootstrapError({required this.detail});
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Sentin8Colors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Sentin8Spacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link_off,
                  size: 44, color: Sentin8Colors.error),
              const SizedBox(height: Sentin8Spacing.lg),
              const Text('This host is not an enrolled serv8 instance',
                  style: Sentin8Text.headlineMedium, textAlign: TextAlign.center),
              const SizedBox(height: Sentin8Spacing.sm),
              SizedBox(
                width: 480,
                child: Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: Sentin8Text.bodyMedium
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
