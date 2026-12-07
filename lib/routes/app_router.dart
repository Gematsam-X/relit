import "package:go_router/go_router.dart";
import "../pages/login.dart";
import "../pages/home.dart";

final GoRouter appRouter = GoRouter(
  initialLocation: "/",

  routes: [
    GoRoute(path: "/login", builder: (context, state) => const LoginPage()),

    // The following two routes point to the same page (the homepage).
    GoRoute(path: "/", builder: (context, state) => const HomePage(title: "Relit (home page)")),
    GoRoute(path: "/home", builder: (context, state) => const HomePage(title: "Relit (home page)"))


  ]
);