// Stub for web — no permission_handler needed
Future<Map<String, bool>> requestPermissions() async {
  return {
    'Camera': true,
    'Microphone': true,
    'Notifications': true,
    'Background': true,
  };
}
