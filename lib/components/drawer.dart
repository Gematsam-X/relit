import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:relit/services/auth_service.dart';

import '../routes/router.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    // Get the current route.
    final currentPath = GoRouterState.of(context).uri.path;

    // Determine the selected destination.
    final selectedIndex = switch (currentPath) {
      '/' || AppRoutes.home => 0,
      '/account-manager' => 1,
      _ => null,
    };
    final isAccountSelected = currentPath == '/account-manager';

    // Get the current user.
    final user = AuthService().currentUser;

    final String userName = user?.displayName ?? 'Utente';
    final String userEmail = user?.email ?? 'Email non disponibile';

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return NavigationDrawer(
      selectedIndex: selectedIndex,

      onDestinationSelected: (index) {
        Navigator.pop(context);

        if (index == selectedIndex) return;

        switch (index) {
          case 0:
            context.go(AppRoutes.home);
            break;
        }
      },

      children: [
        // User profile header.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
          child: Material(
            color: isAccountSelected
                ? colorScheme.secondaryContainer
                : Colors.transparent,
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            child: InkWell(
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              onTap: () {
                Navigator.pop(context);
                if (isAccountSelected) {
                  return;
                } else {
                  context.push('/account-manager');
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: colorScheme.secondaryContainer,
                      foregroundColor: colorScheme.onSecondaryContainer,
                      child: isAccountSelected
                          ? Icon(Icons.person, size: 28)
                          : Icon(Icons.person_outlined, size: 28),
                    ),

                    const SizedBox(width: 14),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            userEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    if (!isAccountSelected)
                      Icon(
                        Icons.chevron_right,
                        color: colorScheme.onSurfaceVariant,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),

        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Divider(),
        ),

        // Navigation destinations.
        const NavigationDrawerDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: Text('Home'),
        ),
      ],
    );
  }
}
