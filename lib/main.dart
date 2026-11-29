// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Serv8:Desk entry point.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'app.dart';

export 'app.dart' show DeskApp;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Mount the semantics tree so assistive tech - and the E2E harness - can
  // read the UI. Flutter web builds it only on demand.
  SemanticsBinding.instance.ensureSemantics();
  runApp(const DeskApp());
}
