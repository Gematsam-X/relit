import "package:firebase_auth/firebase_auth.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

import "../../services/auth_service.dart";

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Controllers
  final emailController = TextEditingController();
  final pwdController = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  // Email validation regex
  static final emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  // Authentication service
  final AuthService _authService = AuthService();

  bool isLoading = false;

  @override
  void dispose() {
    emailController.dispose();
    pwdController.dispose();

    super.dispose();
  }

  // Login existing user
  Future<void> _login() async {
    // Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      isLoading = true;
    });

    try {
      // Login with Firebase
      await _authService.login(
        email: emailController.text.trim(),
        password: pwdController.text,
      );

      if (!mounted) return;

      context.go("/home");
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      final message = switch (e.code) {
        "user-not-found" => "Non esiste un account associato a questa email.",
        "wrong-password" => "La password inserita non è corretta.",
        "invalid-credential" => "Email o password non corrette, o account inesistente. Verifica di esserti registrato e di aver scritto correttamente email e password.",
        "invalid-email" => "L'indirizzo email non è valido.",
        "user-disabled" => "Questo account è stato disabilitato.",
        "network-request-failed" => "Controlla la tua connessione Internet.",
        "too-many-requests" => "Troppi tentativi. Riprova più tardi.",
        "operation-not-allowed" => "L'accesso tramite email non è abilitato.",
        _ => "Errore durante l'accesso: ${e.code}",
      };

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Si è verificato un errore imprevisto.")),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Accedi a Relit")),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: FractionallySizedBox(
            widthFactor: 0.8,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: "Email"),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return "Inserisci un'email";
                      }

                      if (!emailRegex.hasMatch(value.trim())) {
                        return "Inserisci un'email valida";
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: pwdController,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: "Password"),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return "Inserisci una password";
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Signup button
                  ElevatedButton(
                    onPressed: isLoading ? null : _login,
                    child: isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text("Accedi"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
