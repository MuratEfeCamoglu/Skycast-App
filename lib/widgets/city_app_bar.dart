import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Başlıkta şehir adı, yüklenirken yanında küçük spinner gösteren AppBar.
class CityAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CityAppBar({super.key, required this.title, this.isLoading = false});

  final String title;
  final bool isLoading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Row(
        children: [
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
          if (isLoading) ...[
            const SizedBox(width: 10),
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
