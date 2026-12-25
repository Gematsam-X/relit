import "package:firebase_auth/firebase_auth.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";
import "package:relit/components/app_bar.dart";

import "../../services/auth_service.dart";

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Controllers
  final _emailController = TextEditingController();
  final _pwdController = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  // Email validation regex
  final _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  // Authentication service
  final AuthService _authService = AuthService();

  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _pwdController.dispose();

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
      _isLoading = true;
    });

    try {
      // Login with Firebase
      await _authService.login(
        email: _emailController.text.trim(),
        password: _pwdController.text,
      );

      if (!mounted) return;

      context.go("/home");
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      // Translation from Firebase internal errors to human-readable language
      final message = switch (e.code) {
        // Account credentials.
        'user-not-found' || 'wrong-password' || 'invalid-credential' =>
          'Email o password non corrette. Verifica le credenziali e riprova.',

        'user-disabled' =>
          'Questo account è stato disabilitato. Contatta l’assistenza.',

        // Email validation.
        'invalid-email' ||
        'missing-email' => 'Inserisci un indirizzo email valido.',

        // Password validation.
        'missing-password' => 'Inserisci la tua password.',

        // Request limits.
        'too-many-requests' ||
        'quota-exceeded' => 'Troppe richieste. Riprova più tardi.',

        // Network connectivity.
        'network-request-failed' => 'Impossibile connettersi. Controlla la tua connessione Internet e riprova.',

        // Authentication configuration.
        'operation-not-allowed' =>
          'L’accesso tramite email e password non è attualmente abilitato.',

        'app-not-authorized' || 'invalid-api-key' || 'unauthorized-domain' =>
          'Si è verificato un problema di configurazione. Riprova più tardi.',

        // Internal Firebase errors.
        'internal-error' || 'unknown' || 'unknown-error' =>
          'Si è verificato un errore temporaneo. Riprova più tardi.',

        // Unexpected Firebase errors.
        _ => 'Non è stato possibile accedere. Riprova più tardi.',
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
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: RelitAppBar(title: "Accedi", showDrawer: false),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: FractionallySizedBox(
            widthFactor: 0.8,
            child: Column(
              children: [
                Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        decoration: const InputDecoration(labelText: "Email"),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return "Inserisci un'email";
                          }

                          if (!_emailRegex.hasMatch(value.trim())) {
                            return "Inserisci un'email valida";
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _pwdController,
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: "Password",
                        ),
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
                        onPressed: _isLoading ? null : _login,
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text("Accedi"),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.push("/forgot-password"),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Hai dimenticato la password? '),
                        TextSpan(
                          text: 'Clicca qui',
                          style: const TextStyle(
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      
    );
  }
}
