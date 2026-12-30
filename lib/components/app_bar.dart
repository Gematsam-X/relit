import 'package:material_ui/material_ui.dart';
import 'package:relit/components/profile_avatar.dart';

/// Custom AppBar providing a consistent look across all pages.
class RelitAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RelitAppBar({
    super.key,
    required this.title,
    this.showDrawer = true,
    this.showProfileIcon = false,
  });

  final String title;
  final bool showDrawer;
  final bool showProfileIcon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AppBar(
      backgroundColor: colorScheme.surfaceContainer,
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

      actions: [if (showProfileIcon) ProfileAvatar()],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
