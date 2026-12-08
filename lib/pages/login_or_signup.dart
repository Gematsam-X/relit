import "dart:ui";

import "package:material_ui/material_ui.dart";
import "package:firebase_auth/firebase_auth.dart";

import "../services/auth_service.dart";

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Accedi a Relit")),
      body: const Center(child: Column()),
    );
  }
}

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  // Controllers
  final emailController = TextEditingController();
  final pwdController = TextEditingController();
  final nameController = TextEditingController();

  final pwdFocus = FocusNode();

  final _formKey = GlobalKey<FormState>();

  // Authentication service
  final AuthService _authService = AuthService();

  // Loading state
  bool isLoading = false;

  // Validation regex
  final emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );
  final pwdRegex = RegExp(
    r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*()_+\-=\[\]{};:,.<>?]).{8,}$',
  );
  final nameRegex = RegExp(
    r"^[\p{L}\p{M}]+(?:['’\- ][\p{L}\p{M}]+)*$",
    unicode: true,
  );

  // Individual password requirements
  bool get hasMinLength => pwdController.text.length >= 8;

  bool get hasLowercase => RegExp(r'[a-z]').hasMatch(pwdController.text);

  bool get hasUppercase => RegExp(r'[A-Z]').hasMatch(pwdController.text);

  bool get hasNumber => RegExp(r'\d').hasMatch(pwdController.text);

  bool get hasSpecialChar =>
      RegExp(r'[!@#$%^&*()_+\-=\[\]{};:,.<>?]').hasMatch(pwdController.text);

  @override
  void initState() {
    super.initState();

    // Listen for password changes
    pwdController.addListener(_onPasswordChanged);

    // Listen for focus changes
    pwdFocus.addListener(_onFocusChanged);
  }

  void _onPasswordChanged() {
    setState(() {});
  }

  void _onFocusChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    // Remove listeners
    pwdController.removeListener(_onPasswordChanged);
    pwdFocus.removeListener(_onFocusChanged);

    // Release resources
    emailController.dispose();
    pwdController.dispose();
    pwdFocus.dispose();

    super.dispose();
  }

  // Register a new user
  Future<void> _signup() async {
    // Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      // Create Firebase account
      await _authService.signup(
        email: emailController.text.trim(),
        password: pwdController.text,
        displayName: nameController.text.trim(),
      );

      if (!mounted) return;

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Account creato con successo!")),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      // Handle Firebase authentication errors
      String message;

      switch (e.code) {
        case "email-already-in-use":
          message = "Questa email è già registrata.";

        case "weak-password":
          message = "La password è troppo debole.";

        case "invalid-email":
          message = "L'indirizzo email non è valido.";

        case "network-request-failed":
          message = "Controlla la tua connessione Internet.";

        case "too-many-requests":
          message = "Troppi tentativi. Riprova più tardi.";

        case "operation-not-allowed":
          message = "La registrazione tramite email non è abilitata.";

        default:
          message = "Errore durante la registrazione: ${e.code}";
      }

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
      appBar: AppBar(title: const Text("Registrati su Relit")),

      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: FractionallySizedBox(
            widthFactor: 0.8,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: nameController,
                    autocorrect: false,
                    keyboardType: TextInputType.name,
                    decoration: const InputDecoration(labelText: "Nome"),
                  ),
                  // Email field
                  TextFormField(
                    controller: emailController,
                    autocorrect: false,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: "Email"),
                    validator: (t) {
                      if (t == null || t.trim().isEmpty) {
                        return "Inserisci un'email";
                      } else if (!emailRegex.hasMatch(t.trim())) {
                        return "Inserisci un'email valida";
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Password field
                  TextFormField(
                    controller: pwdController,
                    focusNode: pwdFocus,
                    obscureText: true,
                    autocorrect: false,
                    decoration: const InputDecoration(labelText: "Password"),
                    validator: (t) {
                      if (t == null || t.isEmpty) {
                        return "Inserisci una password";
                      } else if (!pwdRegex.hasMatch(t)) {
                        return "La password non rispetta tutti i requisiti";
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 20),

                  // Password requirements panel
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    child: pwdFocus.hasFocus
                        ? _buildPasswordRequirements()
                        : const SizedBox(width: double.infinity),
                  ),

                  const SizedBox(height: 16),

                  // Signup button
                  ElevatedButton(
                    onPressed: isLoading ? null : _signup,
                    child: isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text("Registrati"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Build password requirements panel
  Widget _buildPasswordRequirements() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),

      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),

        child: Container(
          padding: const EdgeInsets.all(16),

          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface
                .withValues(alpha: 0.65),

            borderRadius: BorderRadius.circular(20),

            border: Border.all(
              color: Theme.of(context).colorScheme.outline
                  .withValues(alpha: 0.2),
            ),
          ),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "La password deve contenere:",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),

              const SizedBox(height: 14),

              _PasswordRequirement(
                text: "Almeno 8 caratteri",
                isValid: hasMinLength,
              ),

              _PasswordRequirement(
                text: "Una lettera minuscola",
                isValid: hasLowercase,
              ),

              _PasswordRequirement(
                text: "Una lettera maiuscola",
                isValid: hasUppercase,
              ),

              _PasswordRequirement(
                text: "Almeno un numero",
                isValid: hasNumber,
              ),

              _PasswordRequirement(
                text: "Un carattere speciale",
                isValid: hasSpecialChar,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Individual password requirement
class _PasswordRequirement extends StatelessWidget {
  final String text;
  final bool isValid;

  const _PasswordRequirement({required this.text, required this.isValid});

  @override
  Widget build(BuildContext context) {
    final color = isValid ? Colors.green : Colors.red;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,

      margin: const EdgeInsets.only(bottom: 8),

      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),

      child: Row(
        children: [
          // Animated validation icon
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),

            transitionBuilder: (child, animation) {
              return ScaleTransition(scale: animation, child: child);
            },

            child: Icon(
              isValid ? Icons.check_circle_rounded : Icons.cancel_rounded,
              key: ValueKey(isValid),
              color: color,
              size: 20,
            ),
          ),

          const SizedBox(width: 10),

          // Requirement text
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
