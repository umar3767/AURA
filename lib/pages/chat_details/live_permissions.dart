// SPDX-License-Identifier: AGPL-3.0-or-later
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/key_verification/key_verification_dialog.dart';
import 'package:fluffychat/utils/aura_live/live_frames.dart';
import 'package:fluffychat/utils/aura_live/live_service.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

class LivePermissions extends StatelessWidget {
  const LivePermissions({super.key, required this.room, required this.service});
  final Room room;
  final LiveService service;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final l = L10n.of(context);
      final block = service.blocker(room);
      final reason = switch (block) {
        LiveBlock.room => l.liveBlockRoom,
        LiveBlock.encryption => l.liveBlockEncryption,
        LiveBlock.typing => l.liveBlockTyping,
        LiveBlock.members => l.liveBlockMembers,
        LiveBlock.keys => l.liveBlockKeys,
        LiveBlock.verify => l.liveBlockVerify,
        LiveBlock.deviceLimit => l.liveBlockDeviceLimit,
        LiveBlock.previousDevice => l.liveBlockPreviousDevice,
        null => null,
      };
      Widget row(int bit, IconData icon, String title, String explanation) {
        final enabled = service.consent(room) & bit != 0;
        final status = !enabled
            ? l.liveOff
            : reason ?? switch (service.state(room)) {
                LiveState.active when service.activeModes(room) & bit != 0 =>
                  l.liveActive,
                LiveState.connecting => l.liveConnecting,
                LiveState.unavailable => l.liveUnavailable,
                _ => l.liveWaiting,
              };
        return SwitchListTile.adaptive(
          secondary: Icon(icon),
          title: Text(title),
          subtitle: Text(status),
          value: enabled,
          onChanged: (value) async {
            if (value) {
              final ok = await showDialog<bool>(
                context: context,
                animationStyle: SpatialMotion.menu(context),
                builder: (dialog) => AlertDialog(
                  scrollable: true,
                  title: Text(title),
                  content: Text(explanation),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: Text(l.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: Text(l.liveEnable),
                    ),
                  ],
                ),
              );
              if (!context.mounted || ok != true) return;
            }
            final saved = await service.setPermission(room, bit, value);
            if (!saved && context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(l.liveSaveFailed)));
            }
          },
        );
      }

      return Column(
        children: [
          row(
            shareText,
            Icons.visibility_outlined,
            l.liveShareDraft,
            l.liveDraftExplanation,
          ),
          row(
            shareRecording,
            Icons.mic_none_outlined,
            l.liveShareRecording,
            l.liveRecordingExplanation,
          ),
          if (service.consent(room) != 0 && block == LiveBlock.verify)
            TextButton.icon(
              icon: const Icon(Icons.verified_user_outlined),
              label: Text(l.interactiveVerification),
              onPressed: () async {
                try {
                  final request = await room.client.userDeviceKeys[room.directChatMatrixID]
                      ?.startVerification();
                  if (request == null || !context.mounted) return;
                  await KeyVerificationDialog(request: request).show(context);
                  if (context.mounted) await service.refreshPermission(room);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l.liveBlockVerify)),
                    );
                  }
                }
              },
            ),
          if (service.consent(room) != 0 && reason != null)
            TextButton(
              onPressed: () => service.refreshPermission(room),
              child: Text(l.liveRetry),
            ),
        ],
      );
    },
  );
}
