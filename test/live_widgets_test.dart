// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/l10n/l10n_en.dart';
import 'package:fluffychat/pages/chat/live_panel.dart';
import 'package:fluffychat/pages/chat/recording_view_model.dart';
import 'package:fluffychat/pages/chat_details/live_permissions.dart';
import 'package:fluffychat/utils/aura_live/live_service.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/presence_builder.dart';
import 'package:fluffychat/widgets/typing_animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'live_activity_test.dart' show typingUpdate;
import 'utils/test_client.dart';

class _English extends LocalizationsDelegate<L10n> {
  const _English();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<L10n> load(Locale locale) => SynchronousFuture(L10nEn());
  @override
  bool shouldReload(_English old) => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Client client;
  late SharedPreferences prefs;
  late Room room;
  late UserId peer;
  setUpAll(() async {
    await initializeDateFormatting();
    client = await prepareTestClient();
    client.backgroundSync = false;
    peer = (room = client.rooms.firstWhere(
      (r) => r.isDirectChat && r.membership == Membership.join,
    )).directChatMatrixID!;
    prefs = await SharedPreferences.getInstance();
  });
  tearDownAll(() async => client.dispose());

  Widget app(
    Widget child, {
    bool dark = false,
    bool reduced = false,
    bool rtl = false,
    double scale = 1,
  }) => MaterialApp(
    theme: dark ? ThemeData.dark() : ThemeData.light(),
    localizationsDelegates: const [_English()],
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: reduced,
        highContrast: dark,
        textScaler: TextScaler.linear(scale),
      ),
      child: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Material(child: child),
      ),
    ),
  );

  testWidgets(
    'Real peer, fresh status and native typing take precedence, raw custom payload ignored',
    (tester) async {
      FakeMatrixApi.calledEndpoints.clear();
      final matrix = Matrix(
        clients: [client],
        store: prefs,
        child: Column(
          children: [
            PeerActivity(room: room, style: const TextStyle(fontSize: 13)),
            RoomNameWithActivity(room: room, name: 'Long display name'),
          ],
        ),
      );
      await tester.pumpWidget(app(matrix));
      await tester.pump(const Duration(milliseconds: 10));
      final title = find.byType(PeerActivity);
      final height = tester.getSize(title).height;
      Future<void> status(PresenceType type, {int? ago, String? note}) async {
        client.onPresenceChanged.add(
          CachedPresence(type, ago, note, null, peer),
        );
        await tester.pump();
        await tester.pump();
      }

      await status(PresenceType.online, note: 'Testing');
      expect(find.text('Online · Testing'), findsOneWidget);
      await tester.pump();
      expect(find.text('Online'), findsOneWidget);
      await status(PresenceType.offline);
      expect(find.text('Offline'), findsNWidgets(2));
      await status(PresenceType.unavailable);
      expect(find.text('Away'), findsNWidgets(2));
      await status(PresenceType.offline, ago: 60000);
      expect(find.textContaining('Last seen'), findsNWidgets(2));
      client.onSync.add(typingUpdate(room, [peer]));
      await tester.pump();
      await tester.pump();
      expect(find.byType(TypingAnimation), findsOneWidget);
      expect(find.textContaining('Last seen'), findsNothing);
      expect(tester.getSize(title).height, height);
      client.onToDeviceEvent.add(
        ToDeviceEvent(
          sender: peer,
          type: 'im.aura.live.v1',
          content: {'kind': 'draft', 'text': 'untrusted fixture'},
        ),
      );
      await tester.pump();
      expect(find.textContaining('untrusted fixture'), findsNothing);
      client.onSync.add(typingUpdate(room, []));
      await tester.pump();
      await tester.pump();
      expect(find.byType(TypingAnimation), findsNothing);
      expect(find.textContaining('Last seen'), findsNWidgets(2));
      expect(
        FakeMatrixApi.calledEndpoints.keys.where(
          (k) => k.contains('im.aura.live'),
        ),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Cached list surfaces never look up presence and reset when peer changes',
    (tester) async {
      FakeMatrixApi.calledEndpoints.clear();
      Widget list(String id) => app(
        Matrix(
          clients: [client],
          store: prefs,
          child: PresenceBuilder(
            client: client,
            lookup: false,
            userId: id,
            builder: (context, p) =>
                Text(presenceLabel(context, p) ?? 'Unknown'),
          ),
        ),
      );
      await tester.pumpWidget(list(peer));
      await tester.pump(const Duration(milliseconds: 10));
      client.onPresenceChanged.add(
        CachedPresence(PresenceType.online, null, null, null, peer),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Online'), findsOneWidget);
      await tester.pumpWidget(list('@other:example.org'));
      expect(find.text('Unknown'), findsOneWidget);
      expect(
        FakeMatrixApi.calledEndpoints.keys.where(
          (k) => k.contains('/presence/'),
        ),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets(
    'Consent is off by default and both disclosures can be cancelled across sizes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final service = LiveService(client, prefs);
      addTearDown(service.dispose);
      final keys = prefs.getKeys();
      for (final w in [320, 360, 390, 412, 820]) {
        tester.view.physicalSize = Size(w.toDouble(), 740);
        await tester.pumpWidget(
          app(
            SingleChildScrollView(
              child: LivePermissions(room: room, service: service),
            ),
            dark: w == 320 || w == 412,
            rtl: w == 320,
            scale: w == 320
                ? 1.6
                : w == 360
                ? 1.3
                : 1,
          ),
        );
        final switches = find.byType(Switch);
        expect(switches, findsNWidgets(2));
        for (final control in tester.widgetList<Switch>(switches)) {
          expect(control.value, isFalse);
          expect(control.onChanged, isNotNull);
        }
        await tester.tap(find.text('Show text as I type'));
        await tester.pumpAndSettle();
        expect(find.textContaining('deleted text'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Share voice recording status'));
        await tester.pumpAndSettle();
        expect(find.textContaining('never audio'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(prefs.getKeys(), keys);
    },
  );

  testWidgets('LIVE preview bounds, semantics, edits and reduced motion', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final w in [320, 360, 390, 412, 820]) {
      tester.view.physicalSize = Size(w.toDouble(), 640);
      Widget preview(String text) => app(
        SingleChildScrollView(child: LiveBubble(text: text)),
        dark: w == 320 || w == 412,
        rtl: w == 320,
        scale: w == 320
            ? 1.6
            : w == 360
            ? 1.3
            : 1,
        reduced: w == 320,
      );
      await tester.pumpWidget(preview(''));
      final message = List.filled(35, '👋🏽 مرحبا draft').join(' ');
      await tester.pumpWidget(preview(message));
      await tester.pumpAndSettle();
      expect(find.text('LIVE'), findsOneWidget);
      expect(
        tester.getSize(find.text(message)).width,
        lessThanOrEqualTo(w * .82),
      );
      expect(tester.widget<Text>(find.text(message)).maxLines, 4);
      expect(find.bySemanticsLabel(RegExp('Unsent draft')), findsOneWidget);
      await tester.pumpWidget(preview('corrected'));
      expect(find.text(message), findsNothing);
      expect(find.text('corrected'), findsOneWidget);
      await tester.pumpWidget(preview(''));
      if (w == 320) expect(find.text('LIVE'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('LIVE'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Dots have stable bounds and stop in reduced motion and offstage',
    (tester) async {
      Widget dots(bool on, {bool reduced = false}) => app(
        Center(
          child: TickerMode(enabled: on, child: const TypingAnimation()),
        ),
        reduced: reduced,
      );
      await tester.pumpWidget(dots(true));
      final rect = tester.getRect(find.byType(TypingAnimation));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(find.byType(TypingAnimation)), rect);
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpWidget(dots(false));
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pumpWidget(dots(true, reduced: true));
      expect(tester.getRect(find.byType(TypingAnimation)), rect);
      expect(tester.binding.transientCallbackCount, 0);
    },
  );
  testWidgets(
    'Recorder allocation is not a successful start and resume can fail',
    (tester) async {
      final key = GlobalKey<RecordingViewModelState>();
      var recorder = _Recorder()..permission = false;
      var starts = 0;
      final signals = <bool>[];
      final target = RecordingViewModel(
        key: key,
        createRecorder: () => recorder,
        recordingPath: (name) async => name,
        onStarted: () => starts++,
        onRecordingChanged: signals.add,
        builder: (_, state) => Text(state.isRecording ? 'active' : 'inactive'),
      );
      await tester.pumpWidget(app(target));
      final state = key.currentState!;
      await tester.runAsync(() async {
        await state.startRecording(room);
        await client.database.getAccountData();
      });
      expect(starts, 0);
      expect(recorder.released, 1);
      expect(state.hasRecording, isFalse);
      recorder = _Recorder();
      final ready = state.startRecording(room);
      await tester.pump();
      expect(state.isRecording, isFalse);
      recorder.startGate.complete();
      await ready;
      expect(state.isRecording, isTrue);
      expect(starts, 1);
      await state.pause();
      expect(state.isRecording, isFalse);
      recorder.resumeError = true;
      await state.resume();
      expect(starts, 1);
      expect(state.isRecording, isFalse);
      recorder.resumeError = false;
      await state.resume();
      expect(starts, 2);
      expect(state.isRecording, isTrue);
      var sends = 0;
      await state.stopAndSend((path, duration, wave, name) async {
        sends++;
      });
      expect(sends, 1);
      expect(signals, [true, false, true, false]);
      expect(state.hasRecording, isFalse);
      expect(recorder.released, 1);
      recorder = _Recorder();
      final cancelled = state.startRecording(room);
      await tester.pump();
      state.cancel();
      recorder.startGate.complete();
      await cancelled;
      expect(starts, 2);
      expect(state.isRecording, isFalse);
      expect(recorder.released, 1);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await client.database.getAccountData();
      });
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    },
  );
}

class _Recorder implements AudioRecorder {
  bool permission = true;
  bool resumeError = false;
  final startGate = Completer<void>();
  int released = 0;
  @override
  Future<bool> hasPermission({bool request = true}) async => permission;
  @override
  Future<bool> isEncoderSupported(AudioEncoder encoder) async => true;
  @override
  Future<void> start(RecordConfig config, {required String path}) =>
      startGate.future;
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {
    if (resumeError) throw Exception('resume rejected');
  }

  @override
  Future<String?> stop() async => 'fixture.ogg';
  @override
  Future<void> dispose() async {
    released++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
