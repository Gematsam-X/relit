import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:relit/pages/home/drawer.dart';

import "../../services/auth_service.dart";

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.title});

  final String title;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AuthService _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
      ),

      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Column(
              children: [
                const Text("Ciao!"),

                const SizedBox(width: 10),

                ElevatedButton(
                  onPressed: () {
                    context.go("/landing");
                  },
                  child: const Text("Vai alla pagina di landing"),
                ),
                ElevatedButton(
                  onPressed: () {
                    _authService.logout();
                    context.go("/landing");
                  },
                  child: const Text("Esegui il logout"),
                ),
              ],
            ),
          ],
        ),
      ),
      drawer: AppDrawer(),
    );
  }
}
