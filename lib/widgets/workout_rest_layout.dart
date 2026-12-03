import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../services/rest_countdown.dart';

class WorkoutRestLayout extends StatelessWidget {
  const WorkoutRestLayout({
    super.key,
    required this.countdown,
    required this.child,
  });

  final RestCountdown countdown;
  final Widget child;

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
                          ? 'Descanso $minutes:$remainder'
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
