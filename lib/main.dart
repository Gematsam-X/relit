import 'package:material_ui/material_ui.dart';

import 'routes/app_router.dart';

import "package:firebase_core/firebase_core.dart";

import "firebase_options.dart";

import "package:flutter/foundation.dart";
import "package:firebase_auth/firebase_auth.dart";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (kIsWeb) await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);

  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Relit',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      routerConfig: appRouter,
    );
  }
}
