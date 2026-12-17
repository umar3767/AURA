// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:async';
import 'dart:convert';

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/utils/aura_live/activity.dart';
import 'package:fluffychat/utils/aura_live/typing_signal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

import 'utils/test_client.dart';

SyncUpdate typingUpdate(Room room, List<String> ids) => SyncUpdate.fromJson({
  'next_batch': 'activity',
  'rooms': {
    'join': {
      room.id: {
        'ephemeral': {
          'events': [
            {
              'type': 'm.typing',
              'content': {'user_ids': ids},
            },
          ],
        },
      },
    },
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Client client;
  late Room room;
  late UserId peer;
  setUpAll(() async {
    client = await prepareTestClient();
    client.backgroundSync = false;
    room = client.rooms.firstWhere(
      (r) => r.isDirectChat && r.membership == Membership.join,
    );
    peer = room.directChatMatrixID!;
  });
  tearDownAll(() async => client.dispose());
  testWidgets(
    'Only fresh sync events from the DM peer count, with a bounded lease',
    (tester) async {
      final feed = ActivityFeed(
        client,
        elapsed: () => tester.binding.clock.now().millisecondsSinceEpoch,
      );
      addTearDown(feed.dispose);
      expect(feed.typing(room), isEmpty);
      client.onSync.add(
        typingUpdate(room, [client.userID!, '@other:example.org']),
      );
      await tester.pump();
      expect(feed.typing(room), isEmpty);
      client.onSync.add(typingUpdate(room, [client.userID!, peer]));
      await tester.pump();
      expect(feed.typing(room).single.id, peer);
      await tester.pump(const Duration(seconds: 20));
      client.onSync.add(typingUpdate(room, [peer]));
      await tester.pump();
      await tester.pump(const Duration(seconds: 12));
      expect(feed.typing(room), isNotEmpty);
      await tester.pump(const Duration(seconds: 19));
      expect(feed.typing(room), isEmpty);
      client.onSync.add(typingUpdate(room, [peer]));
      client.onSync.add(typingUpdate(room, []));
      await tester.pump();
      expect(feed.typing(room), isEmpty);
    },
  );
  testWidgets(
    'Group typing filters malformed IDs, is bounded and ends on leave',
    (tester) async {
      FakeMatrixApi.calledEndpoints.clear();
      final group = Room(
        id: const RoomId('!group:example.org'),
        client: client,
      );
      final feed = ActivityFeed(client);
      addTearDown(feed.dispose);
      client.onSync.add(
        typingUpdate(group, [
          'invalid',
          client.userID!,
          '@one:example.org',
          '@two:example.org',
          '@one:example.org',
        ]),
      );
      await tester.pump();
      expect(feed.typing(group).map((u) => u.id), [
        '@one:example.org',
        '@two:example.org',
      ]);
      client.onSync.add(
        typingUpdate(group, [
          for (var i = 0; i < 512; i++) '@user$i:example.org',
        ]),
      );
      await tester.pump();
      expect(feed.typing(group), hasLength(128));
      client.onSync.add(
        SyncUpdate.fromJson({
          'next_batch': 'leave',
          'rooms': {
            'leave': {group.id: <String, dynamic>{}},
          },
        }),
      );
      await tester.pump();
      expect(feed.typing(group), isEmpty);
      expect(
        FakeMatrixApi.calledEndpoints.keys.any(
          (k) => k.contains('/state/m.room.member'),
        ),
        isFalse,
      );
    },
  );

  testWidgets(
    'Foreground, sync errors and expiry invalidate status without replay',
    (tester) async {
      final feed = ActivityFeed(
        client,
        elapsed: () => tester.binding.clock.now().millisecondsSinceEpoch,
      );
      addTearDown(feed.dispose);
      void online() => client.onPresenceChanged.add(
        CachedPresence(PresenceType.online, null, null, null, peer),
      );
      online();
      await tester.pump();
      expect(feed.presence(peer)?.presence, PresenceType.online);
      feed.foreground = false;
      online();
      await tester.pump();
      feed.foreground = true;
      expect(feed.presence(peer), isNull);
      online();
      client.onSyncStatus.add(const SyncStatusUpdate(SyncStatus.error));
      await tester.pump();
      expect(feed.presence(peer), isNull);
      client.onSyncStatus.add(const SyncStatusUpdate(SyncStatus.processing));
      await tester.pump();
      expect(feed.presence(peer), isNull);
      online();
      client.onSyncStatus.add(const SyncStatusUpdate(SyncStatus.finished));
      await tester.pump();
      expect(feed.presence(peer), isNotNull);
      await tester.pump(const Duration(minutes: 6));
      expect(feed.presence(peer), isNull);
    },
  );
  testWidgets(
    'Lookup failure stays unknown, sync wins and stale work cannot revive status',
    (tester) async {
      final pending = <Completer<GetPresenceResponse>>[];
      final feed = ActivityFeed(
        client,
        requestPresence: (_) {
          final result = Completer<GetPresenceResponse>();
          pending.add(result);
          return result.future;
        },
      );
      addTearDown(feed.dispose);
      final lookup = feed.lookup(peer);
      await feed.lookup(peer);
      expect(pending, hasLength(1));
      pending.single.completeError(Exception('Unavailable'));
      await lookup;
      expect(feed.presence(peer), isNull);
      final slow = feed.lookup(peer);
      client.onPresenceChanged.add(
        CachedPresence(PresenceType.offline, null, null, false, peer),
      );
      await tester.pump();
      pending.last.complete(GetPresenceResponse(presence: PresenceType.online));
      await slow;
      expect(feed.presence(peer)?.presence, PresenceType.offline);
      feed.foreground = false;
      feed.foreground = true;
      final other = feed.lookup(peer);
      feed.foreground = false;
      feed.foreground = true;
      pending.last.complete(GetPresenceResponse(presence: PresenceType.online));
      await other;
      expect(feed.presence(peer), isNull);
    },
  );

  testWidgets(
    'Native typing coalesces writes, renews and clears without input content',
    (tester) async {
      final values = <bool>[];
      final start = Completer<void>();
      final signal = TypingSignal((value) async {
        values.add(value);
        if (values.length == 1) await start.future;
      });
      for (var i = 0; i < 100; i++) {
        signal.edited();
      }
      signal.stop();
      expect(values, [true]);
      start.complete();
      await tester.pump();
      expect(values, [true, false]);
      for (var i = 0; i < 21; i++) {
        signal.edited();
        await tester.pump(const Duration(seconds: 1));
      }
      expect(values, [true, false, true, true]);
      await tester.pump(const Duration(seconds: 2));
      expect(values, [true, false, true, true, false]);
      signal.stop();
      await tester.pump(const Duration(minutes: 1));
      expect(values, hasLength(5));
    },
  );

  testWidgets('Rejected typing is non-fatal and does not retry on idle', (
    tester,
  ) async {
    final calls = <bool>[];
    final signal = TypingSignal((value) async {
      calls.add(value);
      throw Exception('Offline');
    });
    signal.edited();
    await tester.pump();
    signal.stop();
    await tester.pump(const Duration(minutes: 1));
    expect(calls, [true, false]);
    expect(tester.takeException(), isNull);
  });

  test(
    'Privacy off is silent, keyboard updates send only native booleans',
    () async {
      final feed = ActivityFeed(client);
      addTearDown(feed.dispose);
      final saved = AppSettings.sendTypingNotifications.value;
      addTearDown(() => AppSettings.sendTypingNotifications.setItem(saved));
      FakeMatrixApi.calledEndpoints.clear();
      await AppSettings.sendTypingNotifications.setItem(false);
      feed.edited(room);
      await Future<void>.delayed(Duration.zero);
      final calls = FakeMatrixApi.calledEndpoints;
      Iterable<dynamic> writes() => calls.entries
          .where((e) => e.key.contains('/typing/'))
          .expand((e) => e.value);
      expect(writes(), isEmpty);
      await AppSettings.sendTypingNotifications.setItem(true);
      for (var i = 0; i < 50; i++) {
        feed.edited(room);
      }
      await FakeMatrixApi.firstWhere(
        (path) => path.contains('/typing/') && writes().isNotEmpty,
      ).timeout(const Duration(seconds: 5));
      feed.foreground = false;
      await FakeMatrixApi.firstWhere(
        (path) => path.contains('/typing/') && writes().length >= 2,
      ).timeout(const Duration(seconds: 5));
      expect(writes().map((b) => jsonDecode(b)['typing']), [true, false]);
      for (final body in writes()) {
        final data = jsonDecode(body) as Map;
        expect(data.keys.every((k) => k == 'typing' || k == 'timeout'), isTrue);
      }
      expect(calls.keys.any((k) => k.contains('/sendToDevice/')), isFalse);
    },
  );
}
