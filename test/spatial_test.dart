// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/pages/chat_list/chat_list_header.dart';
import 'package:fluffychat/pages/settings_style/settings_style.dart';
import 'package:fluffychat/widgets/fluffy_chat_app.dart';
import 'package:fluffychat/widgets/spatial/spatial_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'utils/test_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Client client;
  late SharedPreferences prefs;
  setUpAll(() async {
    await loadAppFonts(fontsToMock: {...kFontsToMock, 'RobotoMono'});
    client = await prepareTestClient();
    client.backgroundSync = false;
    client.userDeviceKeys.clear();
    prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', 'light');
  });

  testGoldens('Spatial navigation, resizing and search', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      FluffyChatApp(
        clients: [client],
        store: prefs,
        appLockSettings: (pincode: null, useBiometrics: false),
        locale: const Locale('ru'),
      ),
    );

    for (final width in [390, 320, 360, 412, 820, 1024, 390]) {
      tester.view.physicalSize = Size(width.toDouble(), 844);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ChatListHeader), findsOneWidget);
      expect(
        tester
            .getSize(find.byKey(const Key('accounts_and_settings_buttons')))
            .width,
        greaterThan(0),
      );
      expect(tester.takeException(), isNull);
    }
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await tester.pump();
    expect(tester.takeException(), isNull);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    await tester.pump();
    expect(tester.takeException(), isNull);
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    final tabRect = tester.getRect(
      find.byKey(const ValueKey(SpatialTab.chats)),
    );
    expect(tabRect.height, greaterThanOrEqualTo(48));
    expect(tabRect.left, closeTo(19, 1));
    expect(tester.getSize(find.byType(TextField).first).height, closeTo(44, 2));
    for (final tab in [
      SpatialTab.calls,
      SpatialTab.contacts,
      SpatialTab.settings,
      SpatialTab.chats,
    ]) {
      await tester.tap(find.byKey(ValueKey(tab)).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // Let pending SQLite operations in the fake Matrix client finish.
      await tester.runAsync(() async {
        for (var i = 0; i < 6; i++) {
          await client.database.getAccountData();
        }
      });
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<SpatialFrame>(find.byType(SpatialFrame).last).tab,
        tab,
      );
      expect(tester.takeException(), isNull);
      if (tab == SpatialTab.settings) {
        await tester.tap(find.byIcon(Icons.format_paint_outlined));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 95));
        expect(find.byType(SettingsStyle), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        expect(find.byType(SettingsStyle), findsNothing);
        expect(find.byIcon(Icons.format_paint_outlined), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
    // Interrupt two transitions before the selection settles.
    for (final tab in [
      SpatialTab.contacts,
      SpatialTab.settings,
      SpatialTab.chats,
    ]) {
      await tester.tap(find.byKey(ValueKey(tab)).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.widget<SpatialFrame>(find.byType(SpatialFrame).last).tab,
      SpatialTab.chats,
    );
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'room');
    tester.view.viewInsets = const FakeViewPadding(bottom: 310);
    await tester.pump();
    expect(find.byKey(const ValueKey(SpatialTab.contacts)), findsNothing);
    expect(find.text('room'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    tester.view.resetViewInsets();
    await tester.pump();
    expect(find.text('room'), findsNothing);
    expect(find.byKey(const ValueKey(SpatialTab.contacts)), findsWidgets);
    await tester.tap(find.byType(ListTile).at(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() async {
      await client.database.getAccountData();
    });
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('chat_page')), findsOneWidget);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final input = find.descendant(
      of: find.byKey(const Key('chat_page')),
      matching: find.byType(TextField),
    );
    expect(input, findsOneWidget);
    final draft = List.filled(
      10,
      'Long multiline message in a narrow viewport',
    ).join(' ');
    await tester.enterText(input, draft);
    await tester.pump(const Duration(milliseconds: 600));
    final send = find.byKey(const Key('send_button'));
    expect(send, findsOneWidget);
    expect(tester.getSize(send).shortestSide, greaterThanOrEqualTo(48));
    expect(tester.widget<TextField>(input).controller?.text, draft);
    expect(tester.getBottomRight(send).dy, lessThanOrEqualTo(360));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.enterText(input, '');
    tester.view.resetViewInsets();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ChatListHeader), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // Drain real SQLite work before advancing the test clock past its lock timer.
    await tester.runAsync(() async {
      await client.database.getAccountData();
    });
    await tester.pump(const Duration(seconds: 11));
  });
}
