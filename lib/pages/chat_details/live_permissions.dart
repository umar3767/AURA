// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:material_ui/material_ui.dart';

/// Matrix 20.0.0 persists and replays the last Olm payload. Until the SDK
/// provides ephemeral delivery, no preference, sender or handler is created.
class LivePermissions extends StatelessWidget {
  const LivePermissions({super.key});
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      children: [
        _UnavailablePermission(
          title: l.liveShareDraft,
          explanation: l.liveDraftExplanation,
          icon: Icons.visibility_outlined,
        ),
        _UnavailablePermission(
          title: l.liveShareRecording,
          explanation: l.liveRecordingExplanation,
          icon: Icons.mic_none_outlined,
        ),
      ],
    );
  }
}

class _UnavailablePermission extends StatelessWidget {
  const _UnavailablePermission({
    required this.title,
    required this.explanation,
    required this.icon,
  });
  final String title;
  final String explanation;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(l.liveUnavailable),
      trailing: const Switch.adaptive(value: false, onChanged: null),
      onTap: () => showDialog<void>(
        context: context,
        animationStyle: SpatialMotion.menu(context),
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(explanation),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.close),
            ),
          ],
        ),
      ),
    );
  }
}
