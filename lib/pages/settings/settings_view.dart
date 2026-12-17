// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:async/async.dart';
import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/fluffy_share.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/avatar.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Result;
import 'package:url_launcher/url_launcher.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../../widgets/mxc_image_viewer.dart';
import '../../widgets/spatial/spatial_frame.dart';
import '../../widgets/spatial/spatial_surface.dart';
import 'settings.dart';

class SettingsView extends StatelessWidget {
  final SettingsController controller;

  const SettingsView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeRoute = GoRouter.of(
      context,
    ).routeInformationProvider.value.uri.path;

    return SpatialBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        bottomNavigationBar: const SpatialNavigation(SpatialTab.settings),
        body: SpatialFrame(
          tab: SpatialTab.settings,
          body: ListTileTheme(
            data: ListTileThemeData(
              iconColor: theme.colorScheme.onSurface,
              minTileHeight: 51,
              horizontalTitleGap: 12,
              titleTextStyle: theme.textTheme.bodyLarge?.copyWith(
                letterSpacing: 0,
                color: theme.colorScheme.onSurface,
                fontSize: 16,
                height: 1.25,
              ),
            ),
            child: ListView(
              key: const Key('SettingsListViewContent'),
              children: <Widget>[
                const SizedBox(height: 19),
                FutureBuilder<Profile>(
                  future: controller.profileFuture,
                  builder: (context, snapshot) {
                    final profile = snapshot.data;
                    final avatar = profile?.avatarUrl;
                    final mxid =
                        Matrix.of(context).client.userID ??
                        L10n.of(context).user;
                    final displayname =
                        profile?.displayName ?? mxid.localpart ?? mxid;
                    final avatarActions = [
                      if (PlatformInfos.isMobile) AvatarAction.camera,
                      AvatarAction.file,
                      if (avatar != null) AvatarAction.remove,
                    ];
                    final avatarButtonStyle = IconButton.styleFrom(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      foregroundColor: theme.colorScheme.onPrimaryContainer,
                      shadowColor: theme.colorScheme.shadow,
                      elevation: 2,
                    );
                    return Column(
                      crossAxisAlignment: .center,
                      mainAxisSize: .min,
                      children: [
                        Stack(
                          children: [
                            Avatar(
                              mxContent: avatar,
                              name: displayname,
                              size: 82,
                              animated: true,
                              onTap: avatar != null
                                  ? () => showDialog(
                                      context: context,
                                      builder: (_) => MxcImageViewer(avatar),
                                    )
                                  : null,
                            ),
                            if (profile != null)
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: avatarActions.length == 1
                                    ? IconButton(
                                        style: avatarButtonStyle,
                                        tooltip: L10n.of(
                                          context,
                                        ).changeYourAvatar,
                                        onPressed: () =>
                                            controller.setAvatarAction(
                                              avatarActions.single,
                                            ),
                                        icon: const Icon(
                                          Icons.camera_alt_outlined,
                                        ),
                                      )
                                    : PopupMenuButton<AvatarAction>(
                                        style: avatarButtonStyle,
                                        tooltip: L10n.of(
                                          context,
                                        ).changeYourAvatar,
                                        onSelected: controller.setAvatarAction,
                                        icon: const Icon(
                                          Icons.camera_alt_outlined,
                                        ),
                                        itemBuilder: (context) => [
                                          for (final action in avatarActions)
                                            PopupMenuItem(
                                              value: action,
                                              child: Row(
                                                mainAxisSize: .min,
                                                spacing: 12,
                                                children: [
                                                  Icon(switch (action) {
                                                    AvatarAction.camera =>
                                                      Icons.camera_alt_outlined,
                                                    AvatarAction.file =>
                                                      Icons.photo_outlined,
                                                    AvatarAction.remove =>
                                                      Icons.delete_outlined,
                                                  }),
                                                  Text(switch (action) {
                                                    AvatarAction.camera =>
                                                      L10n.of(
                                                        context,
                                                      ).openCamera,
                                                    AvatarAction.file =>
                                                      L10n.of(
                                                        context,
                                                      ).openGallery,
                                                    AvatarAction.remove =>
                                                      L10n.of(
                                                        context,
                                                      ).removeYourAvatar,
                                                  }),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SpatialPress(
                          child: TextButton.icon(
                            onPressed: controller.setDisplaynameAction,
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.onSurface,
                              iconColor: theme.colorScheme.onSurface,
                            ),
                            label: Text(
                              displayname,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => FluffyShare.share(mxid, context),
                          style: TextButton.styleFrom(
                            foregroundColor: theme.colorScheme.onSurfaceVariant,
                            iconColor: theme.colorScheme.secondary,
                          ),
                          child: Text(
                            mxid,
                            style: const TextStyle(fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    );
                  },
                ),
                _Group(
                  children: [
                    SwitchListTile.adaptive(
                      controlAffinity: ListTileControlAffinity.trailing,
                      value: controller.cryptoIdentityConnected == true,
                      secondary: const Icon(Icons.backup_outlined),
                      title: Text(L10n.of(context).chatBackup),
                      onChanged: controller.firstRunBootstrapAction,
                      contentPadding: EdgeInsets.only(left: 16, right: 8),
                    ),
                    FutureBuilder(
                      future: Result.capture(
                        Matrix.of(context).client.getAuthMetadata(),
                      ).then((result) => result.asValue?.value),
                      builder: (context, snapshot) {
                        final accountManageUrl =
                            snapshot.data?.accountManagementUri;
                        if (accountManageUrl == null) {
                          return const SizedBox.shrink();
                        }
                        return ListTile(
                          leading: const Icon(Icons.account_circle_outlined),
                          title: Text(L10n.of(context).manageAccount),
                          trailing: const Icon(Icons.open_in_new_outlined),
                          onTap: () => launchUrl(
                            accountManageUrl,
                            mode: LaunchMode.inAppBrowserView,
                          ),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.format_paint_outlined),
                      title: Text(L10n.of(context).changeTheme),
                      tileColor: activeRoute.startsWith('/rooms/settings/style')
                          ? theme.colorScheme.surfaceContainerHigh
                          : null,
                      onTap: () => context.go('/rooms/settings/style'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.notifications_outlined),
                      title: Text(L10n.of(context).notifications),
                      tileColor:
                          activeRoute.startsWith(
                            '/rooms/settings/notifications',
                          )
                          ? theme.colorScheme.surfaceContainerHigh
                          : null,
                      onTap: () => context.go('/rooms/settings/notifications'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.devices_outlined),
                      title: Text(L10n.of(context).devices),
                      onTap: () => context.go('/rooms/settings/devices'),
                      tileColor:
                          activeRoute.startsWith('/rooms/settings/devices')
                          ? theme.colorScheme.surfaceContainerHigh
                          : null,
                    ),
                    ListTile(
                      leading: const Icon(Icons.forum_outlined),
                      title: Text(L10n.of(context).chat),
                      onTap: () => context.go('/rooms/settings/chat'),
                      tileColor: activeRoute.startsWith('/rooms/settings/chat')
                          ? theme.colorScheme.surfaceContainerHigh
                          : null,
                    ),
                    ListTile(
                      leading: const Icon(Icons.shield_outlined),
                      title: Text(L10n.of(context).security),
                      onTap: () => context.go('/rooms/settings/security'),
                      tileColor:
                          activeRoute.startsWith('/rooms/settings/security')
                          ? theme.colorScheme.surfaceContainerHigh
                          : null,
                    ),
                  ],
                ),
                _Group(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.dns_outlined),
                      title: Text(
                        L10n.of(context).aboutHomeserver(
                          Matrix.of(context).client.userID?.domain ??
                              'homeserver',
                        ),
                      ),
                      onTap: () => context.go('/rooms/settings/homeserver'),
                      tileColor:
                          activeRoute.startsWith('/rooms/settings/homeserver')
                          ? theme.colorScheme.surfaceContainerHigh
                          : null,
                    ),
                    ListTile(
                      leading: const Icon(Icons.privacy_tip_outlined),
                      title: Text(L10n.of(context).privacy),
                      onTap: () =>
                          launchUrlString(AppSettings.privacyPolicy.value),
                    ),
                    ListTile(
                      leading: const Icon(Icons.info_outline_rounded),
                      title: Text(L10n.of(context).about),
                      onTap: () => PlatformInfos.showDialog(context),
                    ),
                  ],
                ),
                _Group(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.logout_outlined),
                      title: Text(L10n.of(context).logout),
                      onTap: controller.logoutAction,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: SpatialSurface(
      radius: 22,
      tint: SpatialTokens.group,
      blur: false,
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: ListTile.divideTiles(
            context: context,
            tiles: children,
            color: Theme.of(context).colorScheme.onSurface.withAlpha(18),
          ).toList(),
        ),
      ),
    ),
  );
}
