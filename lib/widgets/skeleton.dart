import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import 'city_app_bar.dart';

/// İlk veri gelene kadar ekran iskeleti; parıltı hareketi azaltılınca durur.
class SkeletonScreen extends StatelessWidget {
  const SkeletonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget box(double height) => Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: AppRadius.lgAll,
      ),
    );
    Widget body = ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      children: [
        box(340),
        const SizedBox(height: 20),
        box(240),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: box(110)),
            const SizedBox(width: 12),
            Expanded(child: box(110)),
          ],
        ),
      ],
    );
    if (!MediaQuery.disableAnimationsOf(context)) {
      body = body
          .animate(onPlay: (c) => c.repeat())
          .shimmer(
            duration: 1200.ms,
            color: AppColors.surface.withValues(alpha: 0.7),
          );
    }
    return Scaffold(
      appBar: const CityAppBar(title: '', isLoading: true),
      body: Semantics(
        label: 'Hava durumu yükleniyor',
        child: ExcludeSemantics(child: body),
      ),
    );
  }
}
