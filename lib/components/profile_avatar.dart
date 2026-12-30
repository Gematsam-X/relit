
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

/// Reusable profile avatar displaying the user's photo or initials.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.radius = 19,
    this.onTap,
  });

  final double radius;
  final VoidCallback? onTap;

  String _getInitials(User? user) {
    final name = user?.displayName?.trim();

    if (name == null || name.isEmpty) return '?';

    return name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: CircleAvatar(
        radius: radius,
        backgroundColor: colorScheme.secondaryContainer,
        foregroundImage: user?.photoURL != null
            ? NetworkImage(user!.photoURL!)
            : null,
        child: Text(
          _getInitials(user),
          style: TextStyle(
            color: colorScheme.onSecondaryContainer,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
