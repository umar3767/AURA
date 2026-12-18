// SPDX-License-Identifier: AGPL-3.0-or-later
// Synthetic room state is populated exactly as the Matrix test fixtures do.
// ignore_for_file: invalid_use_of_internal_member
import 'dart:async';
import 'dart:convert';

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/chat/live_panel.dart';
import 'package:fluffychat/pages/chat_details/live_permissions.dart';
import 'package:fluffychat/utils/aura_live/live_composer.dart';
import 'package:fluffychat/utils/aura_live/live_frames.dart';
import 'package:fluffychat/utils/aura_live/live_peer.dart';
import 'package:fluffychat/utils/aura_live/live_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/encryption/utils/pickle_key.dart';
import 'package:matrix/matrix.dart' hide Client;
import 'package:matrix/matrix.dart' as mx show Client;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vodozemac/vodozemac.dart' as vod;
import 'utils/set_up_vodozemac.dart';

const _marker = 'test-snapshot-b0d57';

class _Endpoint extends FakeMatrixApi {
  _Endpoint(this.id);
  final String id;
  late _Endpoint other;
  late mx.Client client;
  late Room room;
  late LiveService service;
  late Database db;
  late Map<String, dynamic> otk;
  late DeviceKeys device;
  final bodies = <String>[];
  final received = <ToDeviceEvent>[];
  final errors = <Object>[];
  final userData = Object();
  Future<void> init() async {
    final uid = UserId('@$id:example.org');
    final account = vod.Account()..generateOneTimeKeys(1);
    final key = account.oneTimeKeys.entries.first;
    account.markKeysAsPublished();
    db = await databaseFactoryFfi.openDatabase(':memory:');
    client = mx.Client(
      id,
      httpClient: this,
      database: await MatrixSdkDatabase.init(
        id,
        database: db,
        sqfliteFactory: databaseFactoryFfi,
      ),
    );
    await client.init(
      newHomeserver: Uri.parse('https://fakeserver.notexisting'),
      newToken: '1234',
      newDeviceID: DeviceId(id),
      newUserID: uid,
      newOlmAccount: account.toPickleEncrypted(uid.toPickleKey()),
    );
    client.backgroundSync = false;
    otk = {
      'signed_curve25519:${key.key}': client.encryption!.olmManager.signJson({
        'key': key.value.toBase64(),
      }),
    };
    api['POST']!['/client/v3/keys/claim'] = (_) => {
      'one_time_keys': {
        other.client.userID: {other.id: other.otk},
      },
      'failures': <String, dynamic>{},
    };
  }

  Future<void> pair(_Endpoint remote, PeerFactory factory) async {
    other = remote;
    final peer = other.client.userID!;
    final signed = other.client.encryption!.olmManager.signJson({
      'user_id': peer,
      'device_id': other.id,
      'keys': {
        'curve25519:${other.id}': other.client.identityKey,
        'ed25519:${other.id}': other.client.fingerprintKey,
      },
      'algorithms': ['m.olm.v1.curve25519-aes-sha2', 'm.megolm.v1.aes-sha2'],
    });
    device = DeviceKeys.fromJson(signed, client);
    client.userDeviceKeys[peer] = DeviceKeysList(
      peer,
      client,
      outdated: false,
      deviceKeys: {other.id: device},
    );
    await device.setVerified(true, false);
    room = Room(
      client: client,
      id: const RoomId('!live:example.org'),
      summary: RoomSummary.fromJson({
        'm.joined_member_count': 2,
        'm.invited_member_count': 0,
      }),
    );
    await room.postLoad();
    for (final uid in [peer, client.userID!]) {
      room.setState(
        StrippedStateEvent.fromJson({
          'type': 'm.room.member',
          'content': {'membership': 'join'},
          'sender': uid,
          'state_key': uid,
        }),
      );
    }
    room.setState(
      StrippedStateEvent.fromJson({
        'type': 'm.room.encryption',
        'content': {'algorithm': 'm.megolm.v1.aes-sha2'},
        'state_key': '',
        'sender': peer,
      }),
    );
    client.accountData['m.direct'] = BasicEvent(
      type: 'm.direct',
      content: {
        peer: [room.id],
      },
    );
    service = LiveService(
      client,
      await SharedPreferences.getInstance(),
      factory: factory,
    );
  }

  @override
  Future<Response> mockIntercept(Request request) async {
    bodies.add(request.body);
    if (request.url.path.endsWith('/filter')) {
      return Response('{"filter_id":"1234"}', 200);
    }
    if (request.url.path.endsWith('/sync')) {
      return Response('{"next_batch":"1234"}', 200);
    }
    final response = await super.mockIntercept(request);
    if (request.url.path.contains('/sendToDevice/')) {
      expect(request.url.path, contains('m.room.encrypted'));
      final messages = jsonDecode(request.body)['messages'] as Map;
      expect(messages.keys, [other.client.userID]);
      final devices = messages[other.client.userID] as Map;
      expect(devices.keys, [other.id]);
      final event = ToDeviceEvent(
        sender: client.userID!,
        type: EventTypes.Encrypted,
        content: devices[other.id],
      );
      try {
        final plain = await other.client.encryption!.decryptToDeviceEvent(
          event,
        );
        other.received.add(plain);
        other.client.onToDeviceEvent.add(plain);
      } catch (e) {
        errors.add(e);
      }
    }
    return response;
  }

  Future<void> checkStorage() async {
    expect(errors, isEmpty);
    expect(received, isNotEmpty);
    for (final e in received) {
      expect(e.type, LiveService.event);
      expect(e.encryptedContent?['sender_key'], other.client.identityKey);
      expect(jsonEncode(e.content).contains(_marker), isFalse);
    }
    expect(bodies.any((v) => v.contains(_marker)), isFalse);
    expect(
      (await client.database.getLastSentMessageUserDeviceKey(
        other.client.userID!,
        DeviceId(other.id),
      )).join().contains(_marker),
      isFalse,
    );
    for (final table in await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table'",
    )) {
      for (final row in await db.query(table['name'] as String)) {
        for (final field in row.values) {
          final data = field is List<int>
              ? utf8.decode(field, allowMalformed: true)
              : field.toString();
          expect(data.contains(_marker), isFalse);
        }
      }
    }
    expect(
      Logs().outputEvents.any(
        (v) => '${v.title} ${v.exception}'.contains(_marker),
      ),
      isFalse,
    );
    expect(room.lastEvent, isNull);
  }
}

class _PairPeer extends LivePeer {
  _PairPeer(super.onOpen, super.onFrame, super.onLost);
  late _PairPeer other;
  @override
  Future<void> start(List<Map<String, dynamic>> servers) async {}
  @override
  Future<String> local({required bool offer}) async =>
      'm=application 9 UDP/DTLS/SCTP webrtc-datachannel\r\na=fingerprint:sha-256 ${List.filled(32, 'AB').join(':')}\r\n';
  @override
  Future<void> remote(String sdp, {required bool offer}) async {
    if (!offer) {
      other.onOpen();
      onOpen();
    }
  }

  @override
  Future<void> write(String body, bool draft) async {
    scheduleMicrotask(() => other.onFrame(body, draft));
  }
}

Future<void> waitUntil(bool Function() done) async {
  final watch = Stopwatch()..start();
  while (!done()) {
    if (watch.elapsed.inSeconds > 12) fail('Live timeout');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<void> exercisePair(PeerFactory factory) async {
  await setUpVodozemac();
  SharedPreferences.setMockInitialValues({});
  await AppSettings.init(loadWebConfigFile: false);
  final a = _Endpoint('alice'), b = _Endpoint('bob');
  await a.init();
  await b.init();
  await a.pair(b, factory);
  await b.pair(a, factory);
  addTearDown(() async {
    for (final end in [a, b]) {
      end.service.dispose();
      await end.client.dispose(closeDatabase: true);
    }
  });
  for (final e in [a, b]) {
    expect(e.service.consent(e.room), 0);
    e.service.enter(e.room, e.userData, () => true);
  }
  // Neither a group nor an unverified peer may start signaling.
  a.room.summary.mJoinedMemberCount = 3;
  expect(await a.service.setPermission(a.room, shareText, true), isFalse);
  a.room.summary.mJoinedMemberCount = 2;
  await a.device.setVerified(false, false);
  expect(await a.service.setPermission(a.room, shareText, true), isTrue);
  expect(a.service.consent(a.room), shareText);
  expect(a.service.blocker(a.room), LiveBlock.verify);
  expect(a.service.activeModes(a.room), 0);
  expect(b.received, isEmpty);
  await a.service.setPermission(a.room, shareText, false);
  await a.device.setVerified(true, false);
  a.service.leave();
  expect(await a.service.setPermission(a.room, shareRecording, true), isTrue);
  expect(await a.service.setPermission(a.room, shareText, true), isTrue);
  a.service.enter(a.room, a.userData, () => true);
  a.service.edit(a.userData, _marker);
  await waitUntil(() => b.received.isNotEmpty);
  expect(b.service.consent(b.room), 0);
  expect(b.service.preview.value, noPreview);
  expect(a.service.activeModes(a.room), 0);
  final hello = b.received.first;
  final payload = {
    ...hello.content,
    'user': a.client.userID,
    'from': b.id,
    'to': a.id,
  };
  final envelope = {
    ...hello.encryptedContent!,
    'sender_key': b.client.identityKey,
  };
  // Simulate hostile plaintext, stale, wrong recipient, room and key.
  for (final e in [
    ToDeviceEvent.fromJson({
      'type': LiveService.event,
      'sender': b.client.userID,
      'content': payload,
      'encryptedContent': envelope,
    }),
    ToDeviceEvent(
      sender: b.client.userID!,
      type: LiveService.event,
      content: payload,
      encryptedContent: hello.encryptedContent,
    ),
    for (final change in [
      {'room': '!other:example.org'},
      {'at': 0},
      {'from': 'other'},
      {'to': 'other'},
      {'v': 2},
      {'at': DateTime.now().millisecondsSinceEpoch + 60000},
    ])
      ToDeviceEvent(
        sender: b.client.userID!,
        type: LiveService.event,
        content: {...payload, ...change},
        encryptedContent: envelope,
      ),
  ]) {
    a.client.onToDeviceEvent.add(e);
  }
  await Future<void>.delayed(const Duration(milliseconds: 100));
  expect(b.received, hasLength(1));
  b.service.leave();
  expect(await b.service.setPermission(b.room, shareRecording, true), isTrue);
  expect(await b.service.setPermission(b.room, shareText, true), isTrue);
  b.service.enter(b.room, b.userData, () => true);
  await waitUntil(
    () => [a, b].every(
      (e) => e.service.activeModes(e.room) == (shareText | shareRecording),
    ),
  );
  expect(b.service.preview.value, noPreview);
  a.service.edit(a.userData, _marker);
  await waitUntil(() => b.service.preview.value.text == _marker);
  b.service.edit(b.userData, 'مرحبا 👋');
  await waitUntil(() => a.service.preview.value.text == 'مرحبا 👋');
  a.service.edit(a.userData, 'edit');
  a.service.edit(a.userData, 'updated');
  await waitUntil(() => b.service.preview.value.text == 'updated');
  a.service.edit(a.userData, '');
  await waitUntil(() => b.service.preview.value == noPreview);
  b.service.recording(b.userData, true);
  await waitUntil(() => a.service.preview.value.recording);
  b.service.recording(b.userData, false);
  await waitUntil(() => a.service.preview.value == noPreview);
  a.service.leave();
  expect(await a.service.setPermission(a.room, shareText, false), isTrue);
  expect(a.service.consent(a.room), shareRecording);
  expect(a.service.preview.value, noPreview);
  await waitUntil(() => b.service.activeModes(b.room) == 0);
  final count = a.received.length;
  b.client.onToDeviceEvent.add(hello);
  await Future<void>.delayed(const Duration(milliseconds: 80));
  expect(a.received, hasLength(count));
  for (final e in [a, b]) {
    await e.checkStorage();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Two real SDK Olm clients, scoped mutual grant, synthetic SCTP and revocation',
    () async {
      _PairPeer? first;
      await exercisePair((open, frame, lost) {
        final peer = _PairPeer(open, frame, lost);
        if (first != null) {
          first!.other = peer;
          peer.other = first!;
        } else {
          first = peer;
        }
        return peer;
      });
    },
  );

  testWidgets(
    'Profile opt-in, visible sender control, preview, history and stop',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      late _Endpoint a, b;
      _PairPeer? first;
      LivePeer factory(
        void Function() open,
        void Function(String, bool) frame,
        void Function() lost,
      ) {
        final peer = _PairPeer(open, frame, lost);
        if (first != null) {
          first!.other = peer;
          peer.other = first!;
        } else {
          first = peer;
        }
        return peer;
      }

      await tester.runAsync(() async {
        await setUpVodozemac();
        SharedPreferences.setMockInitialValues({});
        await AppSettings.init(loadWebConfigFile: false);
        a = _Endpoint('alice');
        b = _Endpoint('bob');
        await a.init();
        await b.init();
        await a.pair(b, factory);
        await b.pair(a, factory);
      });
      final input = TextEditingController();
      final composer = LiveComposer(
        input,
        (text) => a.service.edit(a.userData, text),
        () => true,
      );
      addTearDown(() async {
        composer.dispose();
        input.dispose();
        for (final e in [a, b]) {
          e.service.dispose();
          await e.client.dispose(closeDatabase: true);
        }
      });
      Widget app(Widget child) => MaterialApp(
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(body: child),
      );
      await tester.pumpWidget(
        app(LivePermissions(room: a.room, service: a.service)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show text as I type'));
      await tester.pumpAndSettle();
      expect(find.textContaining('IP'), findsOneWidget);
      await tester.tap(find.text('Enable'));
      await tester.pumpAndSettle();
      expect(a.service.consent(a.room), shareText);
      await tester.runAsync(() async {
        await b.service.setPermission(b.room, shareText, true);
        a.service.enter(a.room, a.userData, () => true);
        await waitUntil(() => b.received.isNotEmpty);
        b.service.enter(b.room, b.userData, () => true);
        await waitUntil(
          () =>
              a.service.activeModes(a.room) == shareText &&
              b.service.activeModes(b.room) == shareText,
        );
      });
      Widget panel(bool history) => app(
        Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            LivePanel(
              service: a.service,
              room: a.room,
              owner: a.userData,
              composer: composer,
              history: history,
            ),
            TextField(controller: input, onChanged: (_) => composer.userEdit()),
          ],
        ),
      );
      await tester.pumpWidget(panel(false));
      await tester.pumpAndSettle();
      expect(find.text('Your contact can see what you type'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump();
      expect(b.service.preview.value.text, 'a');
      b.service.edit(b.userData, 'incoming');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('incoming'), findsOneWidget);
      await tester.pumpWidget(panel(true));
      expect(find.text('incoming'), findsNothing);
      await tester.pumpWidget(panel(false));
      expect(find.text('incoming'), findsOneWidget);
      await tester.tap(find.text('Your contact can see what you type'));
      await tester.pumpAndSettle();
      expect(a.service.consent(a.room), 0);
      expect(find.text('incoming'), findsNothing);
      expect(b.service.preview.value, noPreview);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 16));
      expect(tester.takeException(), isNull);
    },
  );
}
