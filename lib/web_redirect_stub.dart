// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Non-browser implementation of [redirectTo].
library;

/// Fail closed on a platform with no address bar.
///
/// A desktop or mobile build must supply its own handoff (a system browser plus
/// a custom-scheme return), so this default refuses rather than pretending the
/// user was redirected.
void redirectTo(String url) {
  throw UnsupportedError(
    'No browser redirect on this platform. Supply a handoff flow for: $url',
  );
}
