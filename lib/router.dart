import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/owner_screen.dart';
import 'screens/user_screen.dart';
import 'screens/recordings_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/login',
  redirect: (context, state) {
    final loggedIn = Supabase.instance.client.auth.currentUser != null;
    final onAuth = state.matchedLocation == '/login' ||
        state.matchedLocation == '/register';

    if (!loggedIn && !onAuth) return '/login';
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
