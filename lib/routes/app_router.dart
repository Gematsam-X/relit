import "dart:async";

import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/foundation.dart";
import "package:go_router/go_router.dart";

import "../services/auth_service.dart";

// Pages
import "../pages/onboarding/landing.dart";
import "../pages/home.dart";
import "../pages/auth/login.dart";
import "../pages/auth/signup.dart";
import "../pages/onboarding/account_created_succesfully.dart";
import "../pages/onboarding/splash.dart";

/// Routes accessible without authentication.
const publicRoutes = {"/login", "/signup", "/landing"};

/// Routes that authenticated users should not access.
const guestOnlyRoutes = {"/login", "/signup", "/landing"};

/// Authentication state listener.
final authRefreshListenable = AuthRefreshListenable(AuthService());

// Router configuration.
final GoRouter appRouter = GoRouter(
  initialLocation: "/landing",

  refreshListenable: authRefreshListenable,

  redirect: (context, state) {
    final path = state.uri.path;

    // Wait until Firebase restores the authentication state.
    if (!authRefreshListenable.isInitialized) {
      return path == "/splash" ? null : "/splash";
    }

    // Handle authenticated users.
    if (authRefreshListenable.isAuthenticated) {
      if (guestOnlyRoutes.contains(path) || path == "/splash") {
        return "/home";
      }

      return null;
    }

    // Handle unauthenticated users.
    if (path == "/splash") return "/landing";

    if (!publicRoutes.contains(path)) {
      return "/landing";
    }

    return null;
  },

  routes: [
    // Landing page.
    GoRoute(path: "/landing", builder: (context, state) => const LandingPage()),

    // Homepage.
    GoRoute(
      path: "/home",
      builder: (context, state) => const HomePage(title: "Relit (home page)"),
    ),

    // Authentication pages.
    GoRoute(path: "/login", builder: (context, state) => const LoginPage()),
    GoRoute(path: "/signup", builder: (context, state) => const SignupPage()),

    // Account creation confirmation.
    GoRoute(
      path: "/account-created-succesfully",
      builder: (context, state) {
        final name = state.extra as String?;

        if (name == null) {
          return const LandingPage();
        }

        return AccountCreatedPage(name: name);
      },
    ),

    GoRoute(path: "/splash", builder: (context, state) => const SplashPage()),
  ],
);

// Listens for Firebase Authentication changes.
class AuthRefreshListenable extends ChangeNotifier {
  AuthRefreshListenable(AuthService authService) {
    _subscription = authService.authStateChanges.listen((user) {
      _user = user;
      _initialized = true;

      notifyListeners();
    }, onError: (e) => debugPrint("Authentication stream error: $e"));
  }

  late final StreamSubscription<User?> _subscription;

  User? _user;
  bool _initialized = false;

  bool get isInitialized => _initialized;

  bool get isAuthenticated => _user != null;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
