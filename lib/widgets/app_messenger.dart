import 'package:flutter/material.dart';

/// App-wide messenger key so snackbars work even when a screen's BuildContext
/// has been deactivated (for example after an async settings change).
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
