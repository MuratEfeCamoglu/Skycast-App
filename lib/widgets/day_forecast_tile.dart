import 'package:flutter/material.dart';

import '../models/weather_models.dart';
import '../theme/app_theme.dart';

/// Günlük tahmin satırı: gün/tarih, durum ikonu, (isteğe bağlı) durum metni, en yüksek/en düşük.
class DayForecastTile extends StatelessWidget {
  const DayForecastTile({
    super.key,
    required this.day,
    this.isActive = false,
    this.showDetails = true,
  });

  final DailyForecast day;
  final bool isActive;

  /// `false` ise tarih ve durum metni gizlenir (kompakt satır).
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: isActive
          ? cardDecoration(
              color: AppColors.primarySoft,
              border: AppColors.primarySoftBorder,
              shadow: false,
            )
          : cardDecoration(),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day.day,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: isActive ? AppColors.primary : AppColors.textPrimary,
                  ),
                ),
                if (showDetails) ...[
                  const SizedBox(height: 2),
                  Text(day.date, style: AppText.caption),
                ],
              ],
            ),
          ),
          Icon(
            day.condition.icon(),
            color: day.condition.color(),
            size: 22,
            semanticLabel: day.condition.label(),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: showDetails
                ? Text(
                    day.condition.label(),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  )
                : const SizedBox.shrink(),
          ),
          Text(
            '${day.high}°',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 30,
            child: Text(
              '${day.low}°',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
