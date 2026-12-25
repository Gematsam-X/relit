import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:relit/components/app_bar.dart';
import 'package:relit/components/drawer.dart';

import '../../services/auth_service.dart';

class AccountManager extends StatefulWidget {
  const AccountManager({super.key});

  @override
  State<AccountManager> createState() => _AccountManagerState();
}

class _AccountManagerState extends State<AccountManager> {
  bool _isLoading = false;

  final AuthService _authService = AuthService();

  Future<void> _logout() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      await _authService.logout();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile effettuare il logout.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: RelitAppBar(title: const Text('Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gestisci il tuo account Relit.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 28),

                Card(
                  color: theme.colorScheme.surfaceContainerLow,
                  elevation: 0,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: theme.colorScheme.secondaryContainer,
                          child: Icon(
                            Icons.person_outline,
                            color: theme.colorScheme.onSecondaryContainer,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.displayName ?? 'Utente',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                user?.email ?? 'Email non disponibile',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                Text('Gestione account', style: theme.textTheme.titleMedium),

                const SizedBox(height: 12),

                _AccountAction(
                  icon: Icons.logout_outlined,
                  title: 'Esci dall\'account',
                  description: 'Disconnettiti senza eliminare i tuoi dati.',
                  onTap: _isLoading ? null : _logout,
                ),

                const SizedBox(height: 32),

                Text(
                  'Danger zone',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),

                const SizedBox(height: 12),

                _AccountAction(
                  icon: Icons.person_remove_outlined,
                  title: 'Elimina account',
                  description: 'Elimina definitivamente il tuo account e i dati associati.',
                  destructive: true,
                  onTap: _isLoading ? null : null,
                  // TODO: Implement user (and their data) elimination.
                ),

                if (_isLoading) ...[
                  const SizedBox(height: 24),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
          ),
        ),
      ),
      drawer: AppDrawer(),
    );
  }
}

class _AccountAction extends StatelessWidget {
  const _AccountAction({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final foregroundColor = destructive
        ? theme.colorScheme.error
        : theme.colorScheme.onSurface;

    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, color: foregroundColor),
        title: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(color: foregroundColor),
        ),
        subtitle: Text(description, style: theme.textTheme.bodySmall),
        trailing: Icon(
          Icons.chevron_right,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}
