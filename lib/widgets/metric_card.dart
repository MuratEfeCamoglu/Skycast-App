import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Etiket + değer + alt metinli tek metrik kartı (rüzgar, nem, UV …).
class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.subtext = '',
    this.graphic,
  });

  final String label;
  final String value;
  final String subtext;
  final IconData icon;

  /// Verilirse değer metni yerine gösterilir (gauge, pusula); [value] ekran okuyucuya kalır.
  final Widget? graphic;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.accentIcon),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: AppText.overline,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (graphic case final g?)
            Semantics(
              label: value,
              child: ExcludeSemantics(child: g),
            )
          else
            Text(
              value,
              style: AppText.metricValue,
              overflow: TextOverflow.ellipsis,
            ),
          if (subtext.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtext,
              style: AppText.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// Metrik kartlarını iki sütunlu ızgarada dizer.
class MetricGrid extends StatelessWidget {
  const MetricGrid({super.key, required this.children});

  final List<MetricCard> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < children.length; i += 2)
          Padding(
            padding: EdgeInsets.only(bottom: i + 2 < children.length ? 12 : 0),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: children[i]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
