import "package:go_router/go_router.dart";

import "../pages/onboarding/landing.dart";
import "../pages/home.dart";
import "../pages/auth/login.dart";
import "../pages/auth/signup.dart";
import "../pages/onboarding/account_created_succesfully.dart";

final GoRouter appRouter = GoRouter(
  initialLocation: "/landing",

  routes: [
    // The user will be dropped here when they open the app
    GoRoute(path: "/landing", builder: (context, state) => const LandingPage()),

    // The following two routes point to the same page (the homepage).
    GoRoute(
      path: "/",
      builder: (context, state) => const HomePage(title: "Relit (home page)"),
    ),
    GoRoute(
      path: "/home",
      builder: (context, state) => const HomePage(title: "Relit (home page)"),
    ),

    // The following two routes are fot auth pages.
    GoRoute(path: "/login", builder: (context, state) => const LoginPage()),
    GoRoute(path: "/signup", builder: (context, state) => const SignupPage()),

    // The following route is a greeting page for users who have just created an account.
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
  ],
);
