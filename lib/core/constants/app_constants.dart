class AppConstants {
  AppConstants._();

  // Supabase
  static const String supabaseUrl = 'https://luqztlquggwuszyhvnxu.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_m3PhpLz3issGgGMuQtOqRw_bNDC-YQd';

  // Google Sign-In
  static const String googleClientId =
      'YOUR_ANDROID_CLIENT_ID.apps.googleusercontent.com';
  static const String googleServerClientId =
      'YOUR_WEB_CLIENT_ID.apps.googleusercontent.com';

  // Agora RTC
  static const String agoraAppId = 'bd8afc9e1caf4b638fe6e723fb6893be';
  static const String agoraAppCertificate = 'fe4a5c3ddfca4fb38f0de6f50e4ff6d3';

  // Owner credentials (fixed — only one owner)
  static const String ownerEmail = 'owner@surveillance.app';
  static const String ownerPhone = '+923354100585'; // change to real number

  // Supabase tables
  static const String profilesTable = 'profiles';
  static const String recordingsTable = 'recordings';
  static const String streamRequestsTable = 'stream_requests';

  // Supabase storage bucket
  static const String recordingsBucket = 'recordings';

  // Roles
  static const String roleOwner = 'owner';
  static const String roleUser = 'user';

  // Background service
  static const String bgChannelId = 'surveillance_channel';
  static const String bgChannelName = 'Surveillance Service';
  static const int bgNotificationId = 888;

  // Routes
  static const String routeLogin = '/login';
  static const String routeRegister = '/register';
  static const String routeOwnerLogin = '/owner-login';
  static const String routeOwner = '/owner';
  static const String routeUser = '/user';
}
