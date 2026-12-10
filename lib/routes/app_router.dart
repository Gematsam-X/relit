import "package:go_router/go_router.dart";
import "../pages/landing.dart";
import "../pages/home.dart";
import "../pages/login.dart";
import "../pages/signup.dart";

final GoRouter appRouter = GoRouter(
  initialLocation: "/landing",

  routes: [
    // The user will be dropped here when they open the app
    GoRoute(path: "/landing", builder: (context, state) => const LandingPage()),

    // The following two routes point to the same page (the homepage).
    GoRoute(path: "/", builder: (context, state) => const HomePage(title: "Relit (home page)")),
    GoRoute(path: "/home", builder: (context, state) => const HomePage(title: "Relit (home page)")),

    // The following two routes are fot auth pages.
    GoRoute(path: "/login", builder: (context, state) => const LoginPage()),
    GoRoute(path: "/signup", builder: (context, state) => const SignupPage()),
  ]
);