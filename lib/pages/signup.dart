import "package:material_ui/material_ui.dart";
import "package:firebase_auth/firebase_auth.dart";

import "../services/auth_service.dart";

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

  // Email validation regex
  static final emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  // Password validation regex
  static final pwdRegex = RegExp(
    r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*()_+\-=\[\]{};:,.<>?]).{8,}$',
  );

  // Name validation regex
  static final nameRegex = RegExp(
    r"^[\p{L}\p{M}]+(?:['’\- ][\p{L}\p{M}]+)*$",
    unicode: true,
  );

  @override
  void dispose() {
    emailController.dispose();
    pwdController.dispose();
    nameController.dispose();
    pwdFocus.dispose();

    super.dispose();
  }

  // Register a new user
  Future<void> _signup() async {
    // Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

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

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Account creato con successo!")),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      final message = switch (e.code) {
        "email-already-in-use" => "Questa email è già registrata.",
        "weak-password" => "La password è troppo debole. Prova a usare una combinazione più complesssa.",
        "invalid-email" => "L'indirizzo email non è valido.",
        "network-request-failed" => "Controlla la tua connessione Internet.",
        "too-many-requests" => "Troppi tentativi. Riprova più tardi.",
        "operation-not-allowed" =>
          "La registrazione tramite email non è abilitata.",
        _ => "Errore durante la registrazione: ${e.code}",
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
      appBar: AppBar(title: const Text("Registrati su Relit")),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.8,
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Name field
                    TextFormField(
                      controller: nameController,
                      autocorrect: false,
                      keyboardType: TextInputType.name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: "Nome"),
                      validator: (t) {
                        final name = t?.trim() ?? "";

                        if (name.isEmpty) {
                          return "Inserisci un nome";
                        }

                        if (!nameRegex.hasMatch(name)) {
                          return "Inserisci un nome valido";
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Email field
                    TextFormField(
                      controller: emailController,
                      autocorrect: false,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: "Email"),
                      validator: (t) {
                        final email = t?.trim() ?? "";

                        if (email.isEmpty) {
                          return "Inserisci un'email";
                        }

                        if (!emailRegex.hasMatch(email)) {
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
                      enableSuggestions: false,
                      decoration: const InputDecoration(labelText: "Password"),
                      validator: (t) {
                        if (t == null || t.isEmpty) {
                          return "Inserisci una password";
                        }

                        if (!pwdRegex.hasMatch(t)) {
                          return "La password non rispetta tutti i requisiti";
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 20),

                    // Password requirements
                    _PasswordRequirementsPanel(
                      controller: pwdController,
                      focusNode: pwdFocus,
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
      ),
    );
  }
}

// Password requirements panel
class _PasswordRequirementsPanel extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;

  const _PasswordRequirementsPanel({
    required this.controller,
    required this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, child) {
        return ListenableBuilder(
          listenable: focusNode,
          builder: (context, _) {
            final visible = focusNode.hasFocus;

            return AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: visible
                  ? _buildRequirements(value.text)
                  : const SizedBox(width: double.infinity, height: 0),
            );
          },
        );
      },
    );
  }

  Widget _buildRequirements(String password) {
    final hasMinLength = password.length >= 8;
    final hasLowercase = RegExp(r'[a-z]').hasMatch(password);
    final hasUppercase = RegExp(r'[A-Z]').hasMatch(password);
    final hasNumber = RegExp(r'\d').hasMatch(password);

    final hasSpecialChar = RegExp(r'[!@#$%^&*()_+\-=\[\]{};:,.<>?]')
        .hasMatch(password);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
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

          _PasswordRequirement(text: "Almeno un numero", isValid: hasNumber),

          _PasswordRequirement(
            text: "Un carattere speciale",
            isValid: hasSpecialChar,
          ),
        ],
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
      duration: const Duration(milliseconds: 180),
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
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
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
