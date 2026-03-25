import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.example.testapp/stream_service');

Future<void> startStreamService() async {
  if (kIsWeb) return;
  try {
    await _channel.invokeMethod('startService');
  } catch (_) {}
}

Future<void> stopStreamService() async {
  if (kIsWeb) return;
  try {
    await _channel.invokeMethod('stopService');
  } catch (_) {}
}

Future<void> initBackgroundService() => startStreamService();
Future<void> stopBackgroundService() => stopStreamService();
