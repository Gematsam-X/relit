import "package:material_ui/material_ui.dart";
import "package:go_router/go_router.dart";

class RelitNavBar extends StatelessWidget {
  const RelitNavBar({super.key, required this.currentPath});

  final String currentPath;

  // TODO: Add routes when the corresponding pages are created.
  static const destinations = [
    _NavDestination(
      label: "Home",
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      route: "/home",
    ),
    _NavDestination(
      label: "Appuntamenti",
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month,
      route: null, // TODO: Appointments page.
    ),
    _NavDestination(
      label: "Informazioni mediche personali",
      icon: Icons.folder_outlined,
      selectedIcon: Icons.folder,
      route: null, // TODO: Personal medical informations page.
    ),
    _NavDestination(
      label: "Account",
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      route: "/account-manager",
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final availableDestinations = destinations
        .where((destination) => destination.route != null)
        .toList();

    final selectedIndex = destinations.indexWhere(
      (destination) => destination.route == currentPath,
    );

    return NavigationBar(
      selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
      onDestinationSelected: (index) {
        final route = availableDestinations[index].route;

        if (route == null) return;

        context.go(route);
      },
      destinations: [
        for (final destination in availableDestinations)
          NavigationDestination(
            icon: Icon(destination.icon),
            selectedIcon: Icon(destination.selectedIcon),
            label: destination.label,
          ),
      ],
    );
  }
}

class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String? route;
}
