// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

import 'utils/test_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Audit pinned Olm sender using a synthetic marker in memory', () async {
    final client = await prepareTestClient();
    client.backgroundSync = false;
    addTearDown(client.dispose);
    final devices = client.userDeviceKeys['@alice:example.com']!.deviceKeys;
    const marker = 'synthetic-retention-check';
    for (final device in devices.values) {
      await device.setVerified(true, false);
    }
    FakeMatrixApi.calledEndpoints.clear();
    await client.sendToDeviceEncrypted(
      devices.values.toList(),
      'im.aura.live.v1',
      {'text': marker},
      onlyVerified: true,
    );
    final sent = FakeMatrixApi.calledEndpoints.entries.where(
      (e) => e.key.contains('/sendToDevice/m.room.encrypted'),
    );
    expect(sent, isNotEmpty);
    expect(sent.any((e) => e.value.any((b) => b.contains(marker))), isFalse);
    var retained = false;
    for (final device in devices.values) {
      final last = await client.database.getLastSentMessageUserDeviceKey(
        device.userId,
        device.deviceId!,
      );
      if (last.any((s) => jsonDecode(s)['content']?['text'] == marker)) {
        retained = true;
      }
    }
    expect(
      retained,
      isTrue,
      reason: 'If retention changed, review SDK again before enabling Live.',
    );
    final target = devices.values.first;
    FakeMatrixApi.failToDevice = true;
    try {
      await expectLater(
        client.sendToDeviceEncrypted(
          [target],
          'im.aura.live.v1',
          {'kind': 'recording_start'},
          onlyVerified: true,
        ),
        throwsA(isA<Exception>()),
      );
    } finally {
      FakeMatrixApi.failToDevice = false;
    }
    final queue = await client.database.getToDeviceEventQueue();
    expect(queue, hasLength(1));
    expect(queue.single.type, EventTypes.Encrypted);
    expect(
      jsonEncode(queue.single.content).contains('recording_start'),
      isFalse,
    );
    final retainedStatus = await client.database
        .getLastSentMessageUserDeviceKey(target.userId, target.deviceId!);
    expect(
      retainedStatus.any(
        (s) => jsonDecode(s)['content']?['kind'] == 'recording_start',
      ),
      isTrue,
    );
    FakeMatrixApi.calledEndpoints.clear();
    await client.processToDeviceQueue();
    expect(
      FakeMatrixApi.calledEndpoints.keys.any(
        (path) => path.contains('sendToDevice/m.room.encrypted'),
      ),
      isTrue,
    );
    expect(await client.database.getToDeviceEventQueue(), isEmpty);
  });
}
