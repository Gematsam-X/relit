import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../routes/router.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    // Get the current route.
    final currentPath = GoRouterState.of(context).uri.path;

    // Determine the selected destination.
    final selectedIndex = currentPath == '/' || currentPath == AppRoutes.home
        ? 0
        : null;

    return NavigationDrawer(
      selectedIndex: selectedIndex,

      onDestinationSelected: (index) {
        Navigator.pop(context);

        switch (index) {
          case 0:
            context.go(AppRoutes.home);
            break;
        }
      },

      children: [
        // Header.
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 16, 16),
          child: Text(
            'Relit',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),

        const Divider(),

        // Navigation destinations and drawer options
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: const Text('Nome utente'),
          subtitle: const Text('utente@email.com'),
          onTap: () => context.push("/account-manager"),
        ),
        const NavigationDrawerDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: Text('Home'),
        ),
      ],
    );
  }
}
