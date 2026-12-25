import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:relit/components/app_bar.dart';
import 'package:relit/services/auth_service.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  bool _isLoading = false;

  final AuthService _authService = AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _forgotPassword() async {
    // Validate form fields.
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Dismiss the keyboard.
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    try {
      // Send password reset email.
      await _authService.resetPassword(_emailController.text.trim());

      if (!mounted) return;

      // Show a generic confirmation message.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Se l’indirizzo inserito è associato a un account, '
            'riceverai un’email per reimpostare la password. La mail potrebbe trovarsi nello spam, ricorda di controllare.',
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      // Translation from Firebase internal errors to human-readable language
      final message = switch (e.code) {
        // Invalid email address.
        'invalid-email' ||
        'missing-email' => 'Inserisci un indirizzo email valido.',

        // Account does not exist.
        // Use a generic message to prevent email enumeration.
        'user-not-found' =>
          'Se l’indirizzo inserito è associato a un account, '
              'riceverai un’email per reimpostare la password.',

        // Request limits.
        'too-many-requests' ||
        'quota-exceeded' => 'Troppe richieste. Riprova più tardi.',

        // Network connectivity.
        'network-request-failed' => 'Impossibile connettersi. Controlla la tua connessione Internet e riprova.',

        // Authentication configuration.
        'operation-not-allowed' =>
          'Il recupero della password non è attualmente disponibile.',

        'app-not-authorized' ||
        'invalid-api-key' ||
        'unauthorized-domain' ||
        'unauthorized-continue-uri' =>
          'Si è verificato un problema di configurazione. Riprova più tardi.',

        // Internal Firebase errors.
        'internal-error' || 'unknown' || 'unknown-error' =>
          'Si è verificato un errore temporaneo. Riprova più tardi.',

        // Unexpected Firebase errors.
        _ => 'Non è stato possibile inviare l’email. Riprova più tardi.',
      };

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (e, stackTrace) {
      if (!mounted) return;

      // Log unexpected errors.
      debugPrint('Unexpected password reset error: $e');
      debugPrintStack(stackTrace: stackTrace);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Si è verificato un errore imprevisto. Riprova più tardi.',
          ),
        ),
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
      appBar: const RelitAppBar(
        title: 'Password dimenticata',
        showDrawer: false,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: FractionallySizedBox(
            widthFactor: 0.8,
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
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

                  SizedBox(height: 16),

                  // Signup button
                  ElevatedButton(
                    onPressed: _isLoading ? null : _forgotPassword,
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text("Procedi"),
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
