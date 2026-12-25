import 'package:material_ui/material_ui.dart';

/// Custom AppBar providing a consistent look across all pages.
class RelitAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RelitAppBar({super.key, required this.title, this.showDrawer = true});

  final String title;
  final bool showDrawer;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      title: Text(title),
      leading: showDrawer
          ? Builder(
              builder: (context) => IconButton(
                tooltip: 'Menu',
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            )
          : IconButton(
              tooltip: 'Indietro',
              icon: const BackButtonIcon(),
              onPressed: () => Navigator.maybePop(context),
            ),
      automaticallyImplyLeading: false,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
