import 'package:flutter/material.dart';

import '../services/rest_countdown.dart';

class WorkoutRestLayout extends StatelessWidget {
  const WorkoutRestLayout({
    super.key,
    required this.countdown,
    required this.child,
    this.focused = false,
  });

  final RestCountdown countdown;
  final Widget child;
  final bool focused;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(child: child),
      ListenableBuilder(
        listenable: countdown,
        builder: (context, _) {
          final series = countdown.seriesLabel;
          if (series == null) return const SizedBox.shrink();

          final theme = Theme.of(context);
          final colors = theme.colorScheme;
          final seconds = countdown.secondsRemaining;
          final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
          final remainder = (seconds % 60).toString().padLeft(2, '0');

          final timerText = '$minutes:$remainder';
          if (focused) {
            return Material(
              color: const Color(0xFF18251F),
              elevation: 8,
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            seconds > 0
                                ? Icons.timer_outlined
                                : Icons.check_circle_outline,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  seconds > 0
                                      ? 'Descanso'
                                      : 'Descanso terminado',
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  series,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          if (seconds > 0)
                            Text(
                              timerText,
                              semanticsLabel: 'Descanso $timerText',
                              style: TextStyle(
                                fontFamily: 'Barlow Condensed',
                                fontWeight: FontWeight.w700,
                                fontSize: 35,
                                color: colors.primary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          TextButton(
                            onPressed: countdown.dismiss,
                            child: Text(seconds > 0 ? 'Omitir' : 'Cerrar'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          return Material(
            color: colors.surfaceContainerHigh,
            elevation: 8,
            child: SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 840),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colors.primary.withValues(alpha: .13),
                      foregroundColor: colors.primary,
                      child: Icon(
                        seconds > 0
                            ? Icons.timer_outlined
                            : Icons.check_circle_outline,
                      ),
                    ),
                    title: Text(
                      seconds > 0
                          ? 'Descanso $timerText'
                          : 'Descanso terminado',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    subtitle: Text(
                      series,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: TextButton(
                      onPressed: countdown.dismiss,
                      child: Text(seconds > 0 ? 'Omitir' : 'Cerrar'),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ],
  );
}
