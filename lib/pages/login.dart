import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Accedi o registrati su Relit"),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              "Login Page",
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            ElevatedButton(
              onPressed: () {
                context.push("/home");
              },
              child: const Text("Go to Home"),
            ),
          ],
        ),
      ),
    );
  }
}
