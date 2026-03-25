import 'package:permission_handler/permission_handler.dart';

Future<Map<String, bool>> requestPermissions() async {
  final results = await [
    Permission.camera,
    Permission.microphone,
    Permission.notification,
    Permission.ignoreBatteryOptimizations,
  ].request();

  return {
    'Camera': results[Permission.camera]?.isGranted ?? false,
    'Microphone': results[Permission.microphone]?.isGranted ?? false,
    'Notifications': results[Permission.notification]?.isGranted ?? false,
    'Background': results[Permission.ignoreBatteryOptimizations]?.isGranted ?? false,
  };
}
