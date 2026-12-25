import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Writes one JSON line per event so errors are easy to search in logcat.
void logEvent(String level, String event, [Object? error]) {
  debugPrint(jsonEncode(<String, String>{
    'time': DateTime.now().toIso8601String(),
    'level': level,
    'event': event,
    if (error != null) 'error': '$error',
  }));
}

/// Catches errors that no screen handled.
void installErrorLogging() {
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    logEvent('error', 'flutter_error', details.exception);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    logEvent('error', 'uncaught_error', error);
    return true;
  };
}
