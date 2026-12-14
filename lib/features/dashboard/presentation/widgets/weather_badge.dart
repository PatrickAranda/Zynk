import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/date_format.dart';
import '../../../../core/weather/weather.dart';
import '../../../../core/weather/weather_controller.dart';

/// Current weather on the day's hero card: icon, temperature and sky, plus
/// today's max / min. Tap to refresh.
class WeatherBadge extends ConsumerWidget {
  const WeatherBadge({super.key, required this.color});

  /// Text / icon colour over the hero gradient.
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(weatherProvider);
    if (w == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final where = switch (w.source) {
      LocationSource.live => 'tu ubicación actual',
      LocationSource.saved => 'tu última ubicación guardada',
      LocationSource.profile => 'tu institución o gimnasio',
    };
    final range = w.max == null || w.min == null
        ? null
        : '${w.max!.round()}° / ${w.min!.round()}°';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: Tooltip(
        message:
            '${w.label} según $where · actualizado a las ${EsDate.clock(w.fetchedAt)}. Toca para actualizar.',
        child: Material(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => ref.read(weatherProvider.notifier).refresh(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(w.icon, color: color, size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              w.temperatureLabel,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (w.source != LocationSource.live) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.location_off_outlined,
                                size: 14,
                                color: color.withValues(alpha: 0.8),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          range == null ? w.label : '${w.label} · $range',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: color.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
