// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Browser implementation of [redirectTo] - navigates the tab.
library;

// ignore: avoid_web_libraries_in_flutter
import 'package:web/web.dart' as web;

/// Navigate the current tab to [url] (the hosted sign-in page).
void redirectTo(String url) {
  web.window.location.href = url;
}
