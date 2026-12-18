// SPDX-License-Identifier: AGPL-3.0-or-later
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/aura_live/live_composer.dart';
import 'package:fluffychat/utils/aura_live/live_frames.dart';
import 'package:fluffychat/utils/aura_live/live_service.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

class LivePanel extends StatelessWidget {
  const LivePanel({
    super.key,
    required this.service,
    required this.room,
    required this.owner,
    required this.composer,
    required this.history,
  });
  final LiveService service;
  final Room room;
  final Object owner;
  final LiveComposer composer;
  final bool history;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      if (!service.owns(owner) || service.activeModes(room) & shareText == 0) {
        return const SizedBox.shrink();
      }
      final l = L10n.of(context);
      final theme = Theme.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted &&
            service.owns(owner) &&
            service.activeModes(room) & shareText != 0) {
          composer.arm();
        }
      });
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!history)
            ValueListenableBuilder(
              valueListenable: service.preview,
              builder: (context, preview, _) => LiveBubble(text: preview.text),
            ),
          ValueListenableBuilder(
            valueListenable: composer,
            builder: (context, sharing, _) => TextButton.icon(
              onPressed: () => service.setPermission(room, shareText, false),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 36),
                visualDensity: VisualDensity.compact,
                foregroundColor: sharing
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              icon: Icon(
                sharing
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 16,
              ),
              label: Text(
                sharing ? l.liveEye : l.livePrivate,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: sharing
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                semanticsLabel:
                    '${sharing ? l.liveEye : l.livePrivate}. ${l.liveStop}',
              ),
            ),
          ),
        ],
      );
    },
  );
}

class LiveBubble extends StatelessWidget {
  const LiveBubble({super.key, required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = L10n.of(context).livePreview;
    final bubble = text.isEmpty
        ? const SizedBox.shrink()
        : Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: .82,
              alignment: AlignmentDirectional.centerStart,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(
                  label: label,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(
                        alpha: MediaQuery.highContrastOf(context) ? 1 : .76,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: .18),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 5,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'LIVE',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 10,
                                  letterSpacing: .7,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            text,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
    if (SpatialMotion.reduced(context)) return bubble;
    return AnimatedSwitcher(
      duration: SpatialMotion.release,
      switchInCurve: SpatialMotion.arrive,
      switchOutCurve: SpatialMotion.change,
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: bubble,
    );
  }
}
