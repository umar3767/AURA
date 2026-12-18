// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/aura_live/activity.dart';
import 'package:fluffychat/utils/date_time_extension.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/typing_animation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

String? presenceLabel(BuildContext context, CachedPresence? presence) {
  if (presence == null) return null;
  final l = L10n.of(context);
  if (presence.presence == PresenceType.online) return l.liveOnline;
  final last = presence.lastActiveTimestamp;
  if (last != null &&
      last.millisecondsSinceEpoch > 0 &&
      !last.isAfter(DateTime.now())) {
    return l.liveLastSeen(last.localizedTimeShort(context));
  }
  return presence.presence == PresenceType.unavailable
      ? l.liveAway
      : l.liveOffline;
}

class PresenceBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, CachedPresence? presence) builder;
  final String? userId;
  final Client? client;
  final bool lookup;
  const PresenceBuilder({
    required this.builder,
    this.userId,
    this.client,
    this.lookup = true,
    super.key,
  });
  @override
  State<PresenceBuilder> createState() => _PresenceBuilderState();
}

class _PresenceBuilderState extends State<PresenceBuilder> {
  ActivityFeed? _feed;
  Stream<Set<String>>? _updates;
  String? _id;
  AppLifecycleListener? _listener;

  void _onResume() {
    final user = _id;
    if (mounted && user != null && TickerMode.valuesOf(context).enabled) {
      _feed?.lookup(user);
    }
  }

  @override
  void dispose() {
    _listener?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bind();
  }

  @override
  void didUpdateWidget(PresenceBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bind(fetch: oldWidget.lookup != widget.lookup);
  }

  void _bind({bool fetch = false}) {
    final matrix = Matrix.of(context);
    final feed = matrix.activityFor(widget.client ?? matrix.client);
    final id = widget.userId;
    if (_feed == feed && _id == id && !fetch) return;
    _feed = feed;
    _id = id;
    _updates = id == null ? null : feed.watch(id);
    if (widget.lookup && id != null) {
      _listener ??= AppLifecycleListener(onResume: _onResume);
      feed.lookup(id);
    } else {
      _listener?.dispose();
      _listener = null;
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _updates,
    builder: (context, _) =>
        widget.builder(context, _id == null ? null : _feed!.presence(_id!)),
  );
}

class TypingBuilder extends StatelessWidget {
  final Room room;
  final Widget Function(BuildContext, List<User>) builder;
  const TypingBuilder({required this.room, required this.builder, super.key});
  @override
  Widget build(BuildContext context) {
    final feed = Matrix.of(context).activityFor(room.client);
    return StreamBuilder(
      stream: feed.watch(room.id),
      builder: (context, _) => builder(context, feed.typing(room)),
    );
  }
}

class PeerActivity extends StatelessWidget {
  const PeerActivity({required this.room, required this.style, super.key});
  final Room room;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    if (room.membership != Membership.join) return const SizedBox.shrink();
    final service = Matrix.of(context).liveFor(room.client);
    return ValueListenableBuilder(
      valueListenable: service.preview,
      builder: (context, value, child) =>
          value.recording && service.activeModes(room) != 0
          ? Row(
              children: [
                Icon(
                  Icons.mic_none_outlined,
                  size: 15,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    L10n.of(context).liveRecording,
                    style: style.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          : child!,
      child: PresenceBuilder(
        client: room.client,
        userId: room.directChatMatrixID,
        builder: (context, presence) => TypingBuilder(
          room: room,
          builder: (context, users) {
            final typing = users.isNotEmpty;
            final status = presence?.statusMsg?.trim();
            final color = Theme.of(context).colorScheme.primary;
            final label = typing
                ? L10n.of(context).liveTyping
                : [
                    ?presenceLabel(context, presence),
                    if (status != null && status.isNotEmpty) status,
                  ].join(' · ');
            return Row(
              children: [
                if (!typing && presence?.presence == PresenceType.online) ...[
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.green,
                    ),
                    child: SizedBox.square(dimension: 6),
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    typing
                        ? label.replaceFirst(RegExp(r'(…|\.\.\.)$'), '')
                        : label,
                    semanticsLabel: label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(
                      height: 1.25,
                      color: typing ? color : null,
                    ),
                  ),
                ),
                if (typing) ...[
                  const SizedBox(width: 3),
                  const TypingAnimation(size: 3),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Keep the message preview, timestamp and unread count in their own slots.
class RoomNameWithActivity extends StatelessWidget {
  const RoomNameWithActivity({
    required this.room,
    required this.name,
    super.key,
  });
  final Room room;
  final String name;
  @override
  Widget build(BuildContext context) {
    final title = Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
    if (!room.isDirectChat || room.membership != Membership.join) return title;
    return PresenceBuilder(
      client: room.client,
      userId: room.directChatMatrixID,
      lookup: false,
      builder: (context, presence) {
        final label = presenceLabel(context, presence);
        if (label == null) return title;
        return TypingBuilder(
          room: room,
          builder: (context, users) {
            if (users.isNotEmpty) return title;
            final theme = Theme.of(context);
            return LayoutBuilder(
              builder: (context, bounds) {
                final width = bounds.maxWidth;
                final muted = theme.colorScheme.onSurfaceVariant;
                final style = theme.textTheme.labelSmall?.copyWith(
                  color: muted,
                  fontSize: 11,
                );
                if (width < 175 ||
                    MediaQuery.textScalerOf(context).scale(11) > 14) {
                  return Semantics(
                    label: '$name, $label',
                    excludeSemantics: true,
                    child: title,
                  );
                }
                return Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: width * .43),
                      child: Text(
                        label,
                        style: style,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
