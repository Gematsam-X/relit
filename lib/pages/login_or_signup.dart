import "dart:ui";
import "package:material_ui/material_ui.dart";

import "../routes/app_router.dart";

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Accedi a Relit")),
      body: Center(child: Column()),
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

  final _formKey = GlobalKey<FormState>();

  // Validation regex
  final emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );
  final pwdRegex = RegExp(
    r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*()_+\-=\[\]{};:,.<>?]).{8,}$',
  );

  // Individual password requirements
  bool get hasMinLength => pwdController.text.length >= 8;
  bool get hasLowercase => RegExp(r'[a-z]').hasMatch(pwdController.text);
  bool get hasUppercase => RegExp(r'[A-Z]').hasMatch(pwdController.text);
  bool get hasNumber => RegExp(r'\d').hasMatch(pwdController.text);
  bool get hasSpecialChar =>
      RegExp(r'[!@#$%^&*()_+\-=\[\]{};:,.<>?]').hasMatch(pwdController.text);

  final pwdFocus = FocusNode();

  @override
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
    // Remove listeners and release controllers
    pwdController.removeListener(_onPasswordChanged);

    emailController.dispose();
    pwdController.dispose();

    super.dispose();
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
                  // Email field
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: "Email"),
                    validator: (t) {
                      if (t == null || t.isEmpty) {
                        return "Inserisci un'email";
                      } else if (!emailRegex.hasMatch(t)) {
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
                    onChanged: (value) {
                      setState(() {});
                    },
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
            color: Theme.of(context).colorScheme.surface.withOpacity(0.65),

            borderRadius: BorderRadius.circular(20),

            border: Border.all(
              color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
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
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: color.withOpacity(0.2)),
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
