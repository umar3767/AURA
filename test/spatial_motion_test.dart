// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/l10n/l10n_en.dart';
import 'package:fluffychat/pages/chat/events/swipe_to_reply.dart';
import 'package:fluffychat/pages/chat/message_entrances.dart';
import 'package:fluffychat/utils/adaptive_bottom_sheet.dart';
import 'package:fluffychat/widgets/spatial/spatial_frame.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:fluffychat/widgets/spatial/spatial_surface.dart';
import 'package:fluffychat/widgets/thumbnail_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Load synchronously so the first frame is part of the measurement.
class _English extends LocalizationsDelegate<L10n> {
  const _English();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';
  @override
  Future<L10n> load(Locale locale) => SynchronousFuture(L10nEn());
  @override
  bool shouldReload(_English old) => false;
}

Widget harness(
  Widget child, {
  bool reduced = false,
  bool rtl = false,
  bool contrast = false,
}) => MaterialApp(
  localizationsDelegates: const [_English()],
  home: MediaQuery(
    data: MediaQueryData(
      disableAnimations: reduced,
      highContrast: contrast,
      size: const Size(390, 844),
    ),
    child: Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Material(child: Center(child: child)),
    ),
  ),
);

void main() {
  test(
    'Insert only new live outgoing transactions once across ACK and history',
    () {
      final motion = MessageEntrances();
      void insert(
        String id,
        String? tx, {
        bool sending = true,
        bool live = true,
      }) => motion.inserted(
        eventId: id,
        transactionId: tx,
        localSending: sending,
        liveEdge: live,
      );
      insert('cached', 'old', sending: false);
      insert('pagination', 'history', live: false);
      insert('remote', null);
      expect(motion.take('old'), isFalse);
      expect(motion.take('history'), isFalse);
      expect(motion.take(null), isFalse);
      insert('temp', 'one');
      insert('temp2', 'two');
      expect(motion.take('one'), isTrue);
      insert('confirmed', 'one', sending: false);
      insert('confirmed', 'one');
      expect(motion.take('one'), isFalse);
      expect(motion.take('two'), isTrue);
      insert('offscreen', 'three');
      motion.expire();
      expect(motion.take('three'), isFalse);
    },
  );

  test('Encoded thumbnail cache is bounded by bytes, count and room', () {
    final cache = ThumbnailStore(maxBytes: 8, maxEntries: 3);
    cache.put('a', '1', Uint8List(4));
    cache.put('b', '1', Uint8List(4));
    expect(cache.read('a', '1'), hasLength(4));
    cache.put('a', '2', Uint8List(3));
    expect(cache.read('b', '1'), isNull);
    cache.clear('a');
    expect(cache.bytes, 0);
    cache.put('a', 'big', Uint8List(9));
    expect(cache.bytes, 0);
    for (var i = 0; i < 10000; i++) {
      cache.put(null, '$i', Uint8List(1));
    }
    expect(cache.bytes, 3);
    expect(cache.read(null, '9996'), isNull);
    expect(cache.read(null, '9999'), hasLength(1));
  });

  testWidgets('Reduced motion applies every panel resize in the same layout', (
    tester,
  ) async {
    for (final height in [44.0, 120.0, 0.0, 48.0]) {
      await tester.pumpWidget(
        harness(
          SpatialResize(child: SizedBox(width: 240, height: height)),
          reduced: true,
        ),
      );
      expect(tester.getSize(find.byType(SpatialResize)).height, height);
      expect(tester.takeException(), isNull);
      expect(tester.binding.transientCallbackCount, 0);
    }
  });

  testWidgets('Bubble moves eight pixels without relayout and settles', (
    tester,
  ) async {
    Widget row(bool enter) => harness(
      SpatialArrival(
        enter: enter,
        distance: 8,
        fadeFrom: 0,
        duration: SpatialMotion.message,
        child: const SizedBox(width: 90, height: 36, key: Key('bubble')),
      ),
    );
    final bubble = find.byKey(const Key('bubble'));
    await tester.pumpWidget(row(true));
    final start = tester.getCenter(bubble).dy;
    await tester.pump(const Duration(milliseconds: 75));
    final mid = tester.getCenter(bubble).dy;
    expect(tester.getSize(bubble), const Size(90, 36));
    await tester.pumpWidget(row(false));
    await tester.pump(const Duration(milliseconds: 120));
    final end = tester.getCenter(bubble).dy;
    expect(start - end, closeTo(8, .01));
    expect(mid, inExclusiveRange(end, start));
    await tester.pumpWidget(row(true));
    expect(tester.getCenter(bubble).dy, end);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets(
    'Press cancels on scroll, release retains one tap and fixed hit area',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        harness(
          SpatialPress(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('Tap'),
            ),
          ),
        ),
      );
      final press = find.byType(SpatialPress);
      final rect = tester.getRect(press);
      double scale() => tester
          .widget<Transform>(
            find.descendant(of: press, matching: find.byType(Transform)).first,
          )
          .transform
          .entry(0, 0);
      final gesture = await tester.startGesture(rect.center);
      await tester.pump();
      await tester.pump(SpatialMotion.down);
      expect(scale(), closeTo(.965, .001));
      expect(tester.getRect(press), rect);
      await gesture.moveBy(const Offset(0, 24));
      await gesture.cancel();
      await tester.pump();
      await tester.pump(SpatialMotion.release);
      expect(scale(), 1);
      expect(taps, 0);
      await tester.tap(find.text('Tap'));
      expect(taps, 1);
    },
  );

  testWidgets(
    'Swipe cancellation never triggers reply, spring returns to rest',
    (tester) async {
      var replies = 0;
      await tester.pumpWidget(
        harness(
          SwipeToReply(
            onReply: () => replies++,
            child: const SizedBox(width: 240, height: 52, child: Text('reply')),
          ),
        ),
      );
      final target = find.text('reply');
      final start = tester.getCenter(target);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(90, 0));
      await tester.pump();
      expect(tester.getCenter(target).dx, greaterThan(start.dx + 64));
      await gesture.cancel();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        tester.getCenter(target).dx,
        inExclusiveRange(start.dx, start.dx + 90),
      );
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.getCenter(target), start);
      expect(replies, 0);
    },
  );

  for (final rtl in [false, true]) {
    testWidgets('Tab moves continuously, retargets and respects RTL=$rtl', (
      tester,
    ) async {
      Widget nav(SpatialTab tab, {bool reduced = false}) => harness(
        SpatialTabHost(
          tab: tab,
          child: SizedBox(width: 390, child: SpatialNavigation(tab)),
        ),
        rtl: rtl,
        reduced: reduced,
      );
      final capsule = find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration)
                    .boxShadow
                    ?.firstOrNull
                    ?.blurRadius ==
                10,
      );
      await tester.pumpWidget(nav(SpatialTab.chats));
      final x = tester.getCenter(capsule).dx;
      expect(
        x,
        closeTo(
          tester.getCenter(find.byKey(const ValueKey(SpatialTab.chats))).dx,
          .1,
        ),
      );
      await tester.pumpWidget(nav(SpatialTab.settings));
      await tester.pump(const Duration(milliseconds: 90));
      final mid = tester.getCenter(capsule).dx;
      expect((mid - x) * (rtl ? -1 : 1), greaterThan(0));
      await tester.pumpWidget(nav(SpatialTab.calls));
      expect(tester.getCenter(capsule).dx, closeTo(mid, .01));
      await tester.pump(SpatialMotion.selection);
      expect(
        tester.getCenter(capsule).dx,
        closeTo(
          tester.getCenter(find.byKey(const ValueKey(SpatialTab.calls))).dx,
          .1,
        ),
      );
      await tester.pumpWidget(nav(SpatialTab.contacts, reduced: true));
      expect(
        tester.getCenter(capsule).dx,
        closeTo(
          tester.getCenter(find.byKey(const ValueKey(SpatialTab.contacts))).dx,
          .1,
        ),
      );
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey(SpatialTab.contacts)))
            .label,
        'Contacts',
      );
    });
  }

  testWidgets('Both glass modes and high contrast keep targets identical', (
    tester,
  ) async {
    Rect? initial;
    for (final blur in [false, true]) {
      for (final contrast in [false, true]) {
        await tester.pumpWidget(
          harness(
            SpatialSurface(
              blur: blur,
              child: const SizedBox.square(dimension: 64),
            ),
            contrast: contrast,
          ),
        );
        final rect = tester.getRect(find.byType(SpatialSurface));
        initial ??= rect;
        expect(rect, initial);
        expect(
          find.byType(BackdropFilter),
          blur && !contrast ? findsOneWidget : findsNothing,
        );
      }
    }
  });

  testWidgets(
    'Reduced motion settles immediately, long list stays lazy and focused',
    (tester) async {
      var builds = 0;
      Widget content(int filter) => harness(
        SpatialArrival(
          identity: filter,
          child: Column(
            children: [
              const TextField(),
              Expanded(
                child: ListView.builder(
                  itemExtent: 76,
                  itemCount: 5000,
                  itemBuilder: (_, i) {
                    builds++;
                    return Text('Room $i');
                  },
                ),
              ),
            ],
          ),
        ),
        reduced: true,
      );
      await tester.pumpWidget(content(0));
      final field = find.byType(TextField);
      await tester.enterText(field, 'draft');
      await tester.pump();
      final rect = tester.getRect(field);
      await tester.pumpWidget(content(1));
      expect(tester.getRect(field), rect);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(find.text('draft'), findsOneWidget);
      expect(builds, lessThan(50));
      await tester.pumpWidget(const SizedBox());
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets(
    'Sheet can close during entry and leaves the underlying control',
    (tester) async {
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAdaptiveBottomSheet<void>(
                context: context,
                builder: (_) =>
                    const SizedBox(height: 150, child: Text('panel')),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('panel'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(find.text('panel'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
