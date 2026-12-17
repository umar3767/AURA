// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/intro/aura_onboarding.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/aura_logo.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Bundled AURA artwork resolves in both themes', (tester) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Row(
            children: [
              AuraLogo(size: 96),
              AuraLogo(
                size: 24,
                style: AuraLogoStyle.monochrome,
                decorative: true,
              ),
              AuraLogo(size: 64, style: AuraLogoStyle.tile, decorative: true),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(3));
      for (final image in images) {
        expect(
          manifest.listAssets(),
          contains((image.image as AssetImage).assetName),
        );
      }
      expect(images.first.semanticLabel, 'AURA');
      expect(images.first.color, isNull);
      expect(images[1].excludeFromSemantics, isTrue);
      expect(
        images[1].color,
        brightness == Brightness.dark ? Colors.white : const Color(0xFF253143),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Registration and login use the mark, About uses the tile', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init(loadWebConfigFile: false);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: L10n.localizationsDelegates,
        home: AuraOnboarding(),
      ),
    );
    await tester.pumpAndSettle();
    final logo = find.byType(AuraLogo);
    expect(tester.widget<AuraLogo>(logo).style, AuraLogoStyle.mark);
    await tester.tap(find.text('Already have an account? Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to AURA'), findsOneWidget);
    expect(tester.widget<AuraLogo>(logo).style, AuraLogoStyle.mark);
    PackageInfo.setMockInitialValues(
      appName: 'AURA',
      packageName: 'im.aura.messenger',
      version: '1.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await PlatformInfos.showDialog(tester.element(logo));
    await tester.pumpAndSettle();
    final aboutLogo = find.descendant(
      of: find.byType(AboutDialog),
      matching: logo,
    );
    expect(tester.widget<AuraLogo>(aboutLogo).style, AuraLogoStyle.tile);
    expect(tester.takeException(), isNull);
  });
}
