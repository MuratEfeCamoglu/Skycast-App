import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../controllers/settings_controller.dart';
import '../screens/settings.dart';
import '../theme/app_theme.dart';

/// Başlıkta şehir adı, yüklenirken yanında küçük spinner gösteren AppBar.
/// Sağ üst köşede Ayarlar düğmesi vardır.
class CityAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CityAppBar({super.key, required this.title, this.isLoading = false});

  final String title;
  final bool isLoading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.maybeOf(context);
    return AppBar(
      actions: [
        if (settings != null)
          IconButton(
            tooltip: 'Ayarlar',
            icon: Icon(LucideIcons.settings, color: AppColors.primary),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SettingsScreen(settings: settings),
              ),
            ),
          ),
        const SizedBox(width: 4),
      ],
      title: Row(
        children: [
          Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
          if (isLoading) ...[
            const SizedBox(width: 10),
            SizedBox(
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
