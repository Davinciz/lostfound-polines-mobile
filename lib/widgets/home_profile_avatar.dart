import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/auth/auth_provider.dart';
import '../utils/app_colors.dart';
import '../utils/display_name.dart';

class HomeProfileAvatar extends StatelessWidget {
  final VoidCallback onTap;

  const HomeProfileAvatar({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    AuthProvider? authProvider;
    try {
      authProvider = context.watch<AuthProvider>();
    } on ProviderNotFoundException {
      authProvider = null;
    }

    return Semantics(
      button: true,
      label: 'Profil',
      child: Builder(
        builder: (context) {
          final user = authProvider?.user;
          final palette = AppColors.of(context);
          final photoUrl = user?.profileImageUrl?.trim();
          final initials = displayInitials(user?.name);

          Widget avatar = Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.primary,
            ),
            child: Text(
              initials,
              style: TextStyle(
                color: palette.onPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

          if (photoUrl != null && photoUrl.isNotEmpty) {
            avatar = ClipOval(
              child: SizedBox(
                width: 40,
                height: 40,
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    alignment: Alignment.center,
                    color: palette.primary,
                    child: Text(
                      initials,
                      style: TextStyle(
                        color: palette.onPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return SizedBox(
            width: 48,
            height: 48,
            child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: Center(child: avatar),
              ),
            ),
          );
        },
      ),
    );
  }
}
