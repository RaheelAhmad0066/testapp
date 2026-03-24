import 'dart:io';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.example.testapp/stream_service');

/// Start foreground service — keeps Agora stream alive in background
Future<void> startStreamService() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod('startService');
  } catch (_) {}
}

/// Stop foreground service
Future<void> stopStreamService() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod('stopService');
  } catch (_) {}
}

// Legacy aliases used in existing code
Future<void> initBackgroundService() => startStreamService();
Future<void> stopBackgroundService() => stopStreamService();
