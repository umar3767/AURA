// SPDX-License-Identifier: AGPL-3.0-or-later
import 'dart:convert';

import 'package:fluffychat/utils/aura_live/live_composer.dart';
import 'package:fluffychat/utils/aura_live/live_frames.dart';
import 'package:fluffychat/utils/aura_live/live_peer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Sink extends LivePeer {
  _Sink() : super(() {}, (_, _) {}, () {});
  final writes = <Map<String, dynamic>>[];
  @override
  bool congested = false;
  @override
  Future<void> write(String body, bool draft) async {
    final value = jsonDecode(body) as Map<String, dynamic>;
    if ((value['k'] == 'draft') != draft) throw StateError('Wrong SCTP stream');
    writes.add(value);
  }
}

void main() {
  test('Only a single data m-line and SHA-256 fingerprint is accepted', () {
    final key = List.filled(32, 'FA').join(':');
    final valid =
        'm=application 9 UDP/DTLS/SCTP webrtc-datachannel\r\na=fingerprint:sha-256 $key\r\n';
    expect(LivePeer.fingerprint(valid), endsWith(key.toLowerCase()));
    for (final invalid in [
      valid + valid,
      '${valid}m=audio 9 RTP/AVP 0',
      valid.replaceAll('sha-256', 'sha-1'),
      'x' * 12289,
    ]) {
      expect(() => LivePeer.fingerprint(invalid), throwsA(anything));
    }
  });

  testWidgets(
    'Explicit edits only, restored prefix, IME commit, command, paste and blur',
    (tester) async {
      final input = TextEditingController(text: 'restored');
      final writes = <String>[];
      final gate = LiveComposer(input, writes.add, () => true)..arm();
      addTearDown(() {
        gate.dispose();
        input.dispose();
      });
      void edit(String text) {
        input.text = text;
        gate.userEdit();
      }

      edit('restored!');
      expect(writes, isEmpty);
      edit('');
      edit('a');
      edit('ab');
      edit('a');
      expect(writes.where((s) => s.isNotEmpty), ['a', 'ab', 'a']);
      gate.hide();
      edit('abc');
      expect(writes.last, isEmpty);
      edit('');
      edit('👋🏿');
      expect(writes.last, '👋🏿');
      edit('');
      edit('/');
      edit('/join');
      expect(writes.last, isEmpty);
      edit('');
      edit('private clipboard');
      edit('private clipboard!');
      expect(writes.last, isEmpty);
      edit('');
      input.value = const TextEditingValue(
        text: '文',
        composing: TextRange(start: 0, end: 1),
      );
      gate.userEdit();
      await tester.pump();
      expect(writes.last, isEmpty);
      input.clearComposing();
      await tester.pump();
      expect(writes.last, '文');
      input.clear();
      input.text = 'a';
      await tester.pump();
      edit('ab');
      expect(writes.last, isEmpty);
      edit('');
      gate.disarm();
      edit('z');
      expect(writes.last, isEmpty);
    },
  );

  testWidgets('Session, sequence, channel, expiry and replay guards', (
    tester,
  ) async {
    int now() => tester.binding.clock.now().millisecondsSinceEpoch;
    final sink = _Sink();
    final results = <Preview>[];
    var ready = 0, failures = 0;
    final frames = LiveFrames(
      'pair',
      shareText,
      sink,
      () => true,
      () => ready++,
      results.add,
      () => failures++,
      now: now,
    );
    addTearDown(frames.close);
    String packet(
      String kind,
      int seq, {
      String id = 'pair',
      int age = 0,
      String text = 'a',
      int v = 1,
    }) => jsonEncode({
      'v': v,
      'k': kind,
      'id': id,
      'n': seq,
      'at': now() - age,
      'ttl': 5000,
      if (kind == 'draft') 'text': text,
    });
    frames.open();
    frames.edit('early');
    frames.receive(packet('draft', 2), true);
    expect(results, isEmpty);
    frames.receive(packet('ready', 1), false);
    expect(ready, 1);
    frames.receive('bad', true);
    frames.receive(packet('draft', 2, id: 'old'), true);
    frames.receive(packet('draft', 2, age: 5000), true);
    frames.receive(packet('draft', 2, age: -3000), true);
    frames.receive(packet('draft', 2, v: 2), true);
    frames.receive(packet('draft', 2, text: 'x' * 1025), true);
    frames.receive(packet('draft', 2), false);
    frames.receive(packet('recording', 2), false);
    expect(results, isEmpty);
    expect(failures, 0);
    await tester.pump(const Duration(seconds: 1));
    frames.receive(packet('draft', 4), true);
    frames.receive(packet('draft', 4, text: 'duplicate'), true);
    frames.receive(packet('clear', 3), false);
    expect(results.single.text, 'a');
    await tester.pump(const Duration(seconds: 5));
    expect(results.last, noPreview);
    frames.receive('x' * 4097, true);
    expect(failures, 1);
    frames.close();
    frames.receive(packet('draft', 5), true);
    expect(results.last, noPreview);
  });

  testWidgets(
    'Latest-only snapshots, grapheme/byte bound, congestion and idle teardown',
    (tester) async {
      final sink = _Sink();
      var lost = 0;
      int now() => tester.binding.clock.now().millisecondsSinceEpoch;
      final frames = LiveFrames(
        'pair',
        3,
        sink,
        () => true,
        () {},
        (_) {},
        () => lost++,
        now: now,
      );
      addTearDown(frames.close);
      frames.open();
      await tester.pump();
      frames.receive(jsonEncode(sink.writes.single), false);
      expect(frames.active, isTrue);
      for (var i = 0; i < 100; i++) {
        frames.edit('edit $i');
      }
      await tester.pump(const Duration(milliseconds: 249));
      expect(sink.writes.length, 2);
      await tester.pump(const Duration(milliseconds: 1));
      expect(sink.writes.last['text'], 'edit 99');
      sink.congested = true;
      frames.edit('discard');
      await tester.pump(const Duration(milliseconds: 400));
      frames.edit('latest');
      sink.congested = false;
      await tester.pump(const Duration(milliseconds: 250));
      expect(sink.writes.last['text'], 'latest');
      expect(
        sink.writes.where((w) => w['k'] == 'draft').length,
        lessThanOrEqualTo(4),
      );
      final clipped = LiveFrames.clipped('${'a' * 1022}👩‍💻');
      expect(clipped, 'a' * 1022);
      await tester.pump(const Duration(seconds: 16));
      expect(lost, 1);
    },
  );
}
