import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.example.testapp/screen_share');

/// Start screen share foreground service (required before Agora screen capture)
Future<bool> requestScreenShare() async {
  if (kIsWeb) return false;
  try {
    await _channel.invokeMethod('startScreenShareService');
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> stopScreenShare() async {
  if (kIsWeb) return;
  try {
    await _channel.invokeMethod('stopScreenShare');
  } catch (_) {}
}
