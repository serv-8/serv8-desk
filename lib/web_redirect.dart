// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Platform seam for the sign-in redirect.
///
/// `package:web` imports `dart:js_interop`, which exists only when compiling
/// for the browser. Importing it from the app's composition root would make the
/// whole widget tree unloadable on the Dart VM, so `flutter test` could not run
/// a single widget test - the same seam the SDK uses for `hostname_source`
/// (sentin8-flutter bootstrap/hostname_source.dart).
///
/// The browser build gets the real `window.location` redirect; every other
/// platform gets a redirect it must supply itself, which fails closed by
/// throwing rather than silently doing nothing.
library;

export 'web_redirect_stub.dart'
    if (dart.library.js_interop) 'web_redirect_web.dart';
