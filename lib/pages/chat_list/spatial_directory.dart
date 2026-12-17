// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/date_time_extension.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/matrix_locals.dart';
import 'package:fluffychat/utils/stream_extension.dart';
import 'package:fluffychat/widgets/avatar.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/spatial/spatial_frame.dart';
import 'package:fluffychat/widgets/spatial/spatial_surface.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

typedef _Entry = ({Room room, DateTime? time});

class SpatialDirectory extends StatelessWidget {
  const SpatialDirectory({required this.tab, super.key});
  final SpatialTab tab;

  @override
  Widget build(BuildContext context) {
    final client = Matrix.of(context).client;
    final contacts = tab == SpatialTab.contacts;
    return SpatialFrame(
      tab: tab,
      action: contacts
          ? IconButton(
              icon: const Icon(Icons.person_add_outlined),
              tooltip: L10n.of(context).newChat,
              onPressed: () => context.push('/rooms/newprivatechat'),
            )
          : null,
      body: contacts
          ? StreamBuilder(
              stream: client.onSync.stream
                  .where((s) => s.hasRoomUpdate)
                  .rateLimit(const Duration(seconds: 1)),
              builder: (context, _) {
                if (client.prevBatch == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final seen = <String>{};
                final locals = MatrixLocals(L10n.of(context));
                final sortNames = <Room, String>{};
                final entries = <_Entry>[
                  for (final room in client.rooms)
                    if (room.membership == Membership.join &&
                        !room.isSpace &&
                        room.directChatMatrixID != null &&
                        seen.add(room.directChatMatrixID!))
                      (room: room, time: null),
                ];
                String sortName(Room room) => sortNames[room] ??= room
                    .getLocalizedDisplayname(locals)
                    .toLowerCase();
                entries.sort(
                  (a, b) => sortName(a.room).compareTo(sortName(b.room)),
                );
                return _Entries(entries, contacts: true);
              },
            )
          : _CachedCalls(key: ObjectKey(client), client: client),
    );
  }
}

class _CachedCalls extends StatefulWidget {
  const _CachedCalls({required this.client, super.key});
  final Client client;
  @override
  State<_CachedCalls> createState() => _CachedCallsState();
}

class _CachedCallsState extends State<_CachedCalls> {
  late Future<List<_Entry>> history = _read();

  // Read only local timeline fragments. Do not start a timeline, change read
  // markers, fetch keys or infer whether an invitation was answered.
  Future<List<_Entry>> _read() async {
    final client = widget.client;
    final entries = <_Entry>[];
    final rooms = client.rooms
        .where((r) => !r.isSpace && r.membership == Membership.join)
        .take(50)
        .toList();
    for (final room in rooms) {
      if (!mounted) break;
      final events = await client.database.getEventList(room, limit: 64);
      for (final event in events) {
        if (!event.status.isSynced || event.redacted) continue;
        if (event.type == EventTypes.CallInvite ||
            (event.type == RtcNotificationContent.eventType &&
                event.tryParseRtcNotificationContent() != null)) {
          entries.add((room: room, time: event.originServerTs));
        }
      }
    }
    entries.sort((a, b) => b.time!.compareTo(a.time!));
    return entries;
  }

  Future<void> _reload() async {
    setState(() => history = _read());
    try {
      await history;
    } catch (_) {
      // The FutureBuilder below owns the retry state.
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: history,
    builder: (context, snapshot) {
      final l = L10n.of(context);
      if (snapshot.hasError) {
        return Center(
          child: TextButton.icon(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            label: Text('${l.oopsSomethingWentWrong} ${l.tryAgain}'),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      return RefreshIndicator(
        onRefresh: _reload,
        child: _Entries(snapshot.requireData, contacts: false),
      );
    },
  );
}

class _Entries extends StatelessWidget {
  const _Entries(this.entries, {required this.contacts});
  final List<_Entry> entries;
  final bool contacts;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListView.builder(
      key: PageStorageKey(contacts),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount:
          entries.length + (contacts ? 0 : 1) + (entries.isEmpty ? 1 : 0),
      itemBuilder: (context, index) {
        final hint = !contacts && index == 0;
        if (hint || entries.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              hint
                  ? l.spatialCached
                  : contacts
                  ? l.spatialNoContacts
                  : l.spatialNoCalls,
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: hint ? 13 : 16),
            ),
          );
        }
        final entry = entries[contacts ? index : index - 1];
        final room = entry.room;
        final title = room.getLocalizedDisplayname(MatrixLocals(l));
        return ListTile(
          shape: BorderDirectional(
            bottom: BorderSide(
              color: Theme.of(context).colorScheme.onSurface.withAlpha(21),
            ),
          ),
          contentPadding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 14),
          minTileHeight: SpatialTokens.rowHeight,
          horizontalTitleGap: 12,
          leading: Avatar(
            name: title,
            mxContent: room.avatar,
            size: narrow ? 46 : 52,
          ),
          title: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          subtitle: Text(
            contacts
                ? room.directChatMatrixID ?? title
                : '${l.spatialInvite} · ${entry.time!.localizedDetailedTime(context)}',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          onTap: () => context.push('/rooms/${room.id}'),
        );
      },
    );
  }
}
