// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/themes.dart';
import 'package:fluffychat/pages/chat_list/chat_list.dart';
import 'package:fluffychat/pages/chat_list/navigation_rail.dart';
import 'package:fluffychat/widgets/spatial/spatial_frame.dart';
import 'package:fluffychat/widgets/spatial/spatial_surface.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'chat_list_body.dart';
import 'spatial_directory.dart';

class ChatListView extends StatelessWidget {
  final ChatListController controller;

  const ChatListView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final tab = controller.tab;
    final chats = tab == SpatialTab.chats;
    return PopScope(
      canPop:
          chats && !controller.isSearchMode && controller.activeSpaceId == null,
      onPopInvokedWithResult: (pop, _) {
        if (pop) return;
        if (!chats) {
          context.go('/rooms');
          return;
        }
        if (controller.activeSpaceId != null) {
          controller.clearActiveSpace();
          return;
        }
        if (controller.isSearchMode) {
          controller.cancelSearch();
          return;
        }
      },
      child: Row(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: AnimatedSize(
              duration: FluffyThemes.animationDuration,
              curve: FluffyThemes.animationCurve,
              child:
                  (FluffyThemes.isColumnMode(context) ||
                      AppSettings.displayNavigationRail.value)
                  ? SpacesNavigationRail(
                      activeSpaceId: controller.activeSpaceId,
                      onGoToChats: () {
                        controller.clearActiveSpace();
                        if (!chats) context.go('/rooms');
                      },
                      onGoToSpaceId: (id) {
                        if (!chats) context.go('/rooms');
                        controller.setActiveSpace(id);
                      },
                    )
                  : SizedBox(
                      width: 0,
                      height: MediaQuery.sizeOf(context).height,
                    ),
            ),
          ),
          if (FluffyThemes.isColumnMode(context) ||
              AppSettings.displayNavigationRail.value)
            if (FluffyThemes.isColumnMode(context))
              Container(width: 1, color: Theme.of(context).dividerColor),

          Expanded(
            child: GestureDetector(
              onTap: FocusManager.instance.primaryFocus?.unfocus,
              excludeFromSemantics: true,
              behavior: HitTestBehavior.translucent,
              child: SpatialBackground(
                child: Scaffold(
                  backgroundColor: Colors.transparent,
                  bottomNavigationBar:
                      chats &&
                          (controller.isSearchMode ||
                              controller.activeSpaceId != null)
                      ? null
                      : SpatialNavigation(tab),
                  body: chats
                      ? ChatListViewBody(controller)
                      : SpatialDirectory(key: ValueKey(tab), tab: tab),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
