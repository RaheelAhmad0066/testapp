import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/owner_screen.dart';
import 'screens/owner_login_screen.dart';
import 'screens/user_screen.dart';
import 'screens/recordings_screen.dart';

final appRouter = GoRouter(
  // Web opens owner login, mobile opens user login
  initialLocation: kIsWeb ? '/owner-login' : '/login',
  redirect: (context, state) {
    final loggedIn = Supabase.instance.client.auth.currentUser != null;
    final loc = state.matchedLocation;
    final onAuth = loc == '/login' ||
        loc == '/register' ||
        loc == '/owner-login';

    if (!loggedIn && !onAuth) {
      return kIsWeb ? '/owner-login' : '/login';
    }
    return null;
  },
  routes: [
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/owner-login',
      builder: (context, state) => const OwnerLoginScreen(),
    ),
    GoRoute(
      path: '/owner',
      builder: (context, state) => const OwnerScreen(),
    ),
    GoRoute(
      path: '/owner/recordings/:userId',
      builder: (context, state) => RecordingsScreen(
        userId: state.pathParameters['userId']!,
      ),
    ),
    GoRoute(
      path: '/user',
      builder: (context, state) => const UserScreen(),
    ),
  ],
);
