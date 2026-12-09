import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/auth_provider.dart';

// Placeholder screens
import 'screens/auth/welcome_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/workout/edit_exercise_screen.dart';
import 'screens/workout/exercise_detail_screen.dart';
import 'screens/workout/prescribe_workout_screen.dart';
import 'screens/workout/workout_screen.dart';
import 'screens/admin/add_user_screen.dart';
import 'screens/profile/edit_profile_screen.dart';

final goRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final isAuth = authState.value != null;
      final isLoggingIn = state.matchedLocation == '/' || 
                          state.matchedLocation == '/login' || 
                          state.matchedLocation == '/register';

      if (!isAuth && !isLoggingIn) return '/';
      if (isAuth && isLoggingIn) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/workout',
        builder: (context, state) => const WorkoutScreen(),
      ),
      GoRoute(
        path: '/workout/outdoor',
        builder: (context, state) => const WorkoutScreen(category: 'NaRua'),
      ),
      GoRoute(
        path: '/workout/suggested',
        builder: (context, state) => const WorkoutScreen(category: 'Sugeridos'),
      ),
      GoRoute(
        path: '/prescribe-workout',
        builder: (context, state) => const PrescribeWorkoutScreen(),
      ),
      GoRoute(
        path: '/exercise/:id',
        builder: (context, state) => ExerciseDetailScreen(
          exerciseId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/edit-exercise/:id',
        builder: (context, state) => EditExerciseScreen(
          exerciseId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/add-user',
        builder: (context, state) => const AddUserScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/edit-profile',
        builder: (context, state) => const EditProfileScreen(),
      ),
    ],
  );
});
