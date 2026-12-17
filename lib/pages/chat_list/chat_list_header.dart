// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/themes.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/chat_list/chat_list.dart';
import 'package:fluffychat/pages/chat_list/client_chooser_button.dart';
import 'package:fluffychat/utils/sync_status_localization.dart';
import 'package:fluffychat/widgets/aura_logo.dart';
import 'package:fluffychat/widgets/spatial/spatial_glyph.dart';
import 'package:fluffychat/widgets/spatial/spatial_motion.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';

import '../../widgets/matrix.dart';
import '../../widgets/spatial/spatial_surface.dart';

class ChatListHeader extends StatelessWidget {
  final ChatListController controller;
  final bool globalSearch;

  const ChatListHeader({
    super.key,
    required this.controller,
    this.globalSearch = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = Matrix.of(context).client;
    final isColumnMode = FluffyThemes.isColumnMode(context);

    final l = L10n.of(context);
    final searching = controller.isSearchMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpatialResize(
          alignment: AlignmentDirectional.bottomStart,
          child: searching
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SpatialPress(
                          child: TextButton.icon(
                            onPressed: () => context.go('/rooms/settings'),
                            icon: const AuraLogo(
                              size: 24,
                              style: AuraLogoStyle.monochrome,
                              decorative: true,
                            ),
                            label: const Text(
                              'AURA',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        ClientChooserButton(controller),
                        SpatialPress(
                          child: IconButton(
                            tooltip: l.newChat,
                            onPressed: () =>
                                context.go('/rooms/newprivatechat'),
                            icon: SpatialGlyph(
                              SpatialSymbol.edit,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(l.messages, style: SpatialTokens.heading),
                    ),
                  ],
                ),
        ),
        StreamBuilder(
          key: const ValueKey('chat-search'),
          stream: client.onSyncStatus.stream,
          builder: (context, snapshot) {
            final status =
                client.onSyncStatus.value ??
                const SyncStatusUpdate(SyncStatus.waitingForResponse);
            final hide =
                client.onSync.value != null &&
                status.status != SyncStatus.error &&
                client.prevBatch != null;
            return TextField(
              controller: controller.searchController,
              onTap: searching ? null : controller.startSearch,
              focusNode: controller.searchFocusNode,
              textInputAction: TextInputAction.search,
              onChanged: (text) =>
                  controller.onSearchEnter(text, globalSearch: globalSearch),
              decoration: InputDecoration(
                filled: true,
                fillColor: theme.brightness == Brightness.light
                    ? SpatialTokens.panel
                    : theme.colorScheme.surface,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                prefixIconConstraints: BoxConstraints(
                  minWidth: 42,
                  maxWidth: searching ? 48 : 42,
                  minHeight: 44,
                  maxHeight: searching ? 48 : 44,
                ),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: theme.brightness == Brightness.light
                        ? const Color(0x99FFFFFF)
                        : theme.dividerColor,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: theme.colorScheme.primary.withAlpha(110),
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                hintText: hide ? l.search : status.calcLocalizedString(context),
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.normal,
                ),

                prefixIcon: hide
                    ? controller.isSearchMode
                          ? IconButton(
                              tooltip: L10n.of(context).cancel,
                              icon: const SpatialArrival(
                                distance: 0,
                                fadeFrom: 0,
                                duration: SpatialMotion.micro,
                                child: Icon(Icons.close_outlined),
                              ),
                              onPressed: controller.cancelSearch,
                              color: theme.colorScheme.onPrimaryContainer,
                            )
                          : isColumnMode ||
                                (controller.spaces.isEmpty &&
                                    !AppSettings.displayNavigationRail.value)
                          ? IconButton(
                              tooltip: L10n.of(context).search,
                              onPressed: controller.startSearch,
                              icon: SpatialGlyph(
                                SpatialSymbol.search,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            )
                          : IconButton(
                              tooltip: L10n.of(context).displayNavigationRail,
                              onPressed: controller.openNavrail,
                              icon: Icon(
                                Icons.menu,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            )
                    : SizedBox(
                        width: 8,
                        height: 8,
                        child: Center(
                          child: CircularProgressIndicator.adaptive(
                            strokeWidth: 2,
                            value: status.progress,
                          ),
                        ),
                      ),
                suffixIcon: controller.isSearchMode && globalSearch
                    ? controller.isSearching
                          ? const Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: 10.0,
                                horizontal: 12,
                              ),
                              child: SizedBox.square(
                                dimension: 24,
                                child: CircularProgressIndicator.adaptive(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : IconButton(
                              onPressed: controller.setServer,
                              tooltip:
                                  controller.searchServer ??
                                  client.homeserver?.host ??
                                  l.search,
                              icon: const Icon(Icons.dns_outlined),
                            )
                    : null,
              ),
            );
          },
        ),
        if (!searching)
          LayoutBuilder(
            builder: (context, bounds) => SingleChildScrollView(
              primary: false,
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 5,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minWidth: bounds.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      spacing: 5,
                      children: [
                        for (final filter in const [
                          ActiveFilter.allChats,
                          ActiveFilter.unread,
                          ActiveFilter.groups,
                        ])
                          _Filter(
                            filter.toLocalizedString(context),
                            filter == controller.activeFilter,
                            () => controller.setActiveFilter(filter, null),
                          ),
                      ],
                    ),
                  ),
                  _Filter(
                    l.messages,
                    controller.activeFilter == ActiveFilter.messages,
                    () =>
                        controller.setActiveFilter(ActiveFilter.messages, null),
                  ),
                  for (final tag in controller.roomTags.keys)
                    _Filter(
                      tag.replaceFirst('u.', ''),
                      tag == controller.activeTag,
                      () => controller.setActiveFilter(ActiveFilter.tag, tag),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: SpatialPress(
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: SpatialMotion.time(context, SpatialMotion.selection),
            curve: SpatialMotion.change,
            alignment: Alignment.center,
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width <= 360 ? 6 : 10,
            ),
            constraints: const BoxConstraints(minHeight: 36, minWidth: 48),
            decoration: BoxDecoration(
              borderRadius: radius,
              color: selected
                  ? (theme.brightness == Brightness.light
                        ? const Color(0x99FFFFFF)
                        : theme.colorScheme.surface)
                  : Colors.transparent,
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x10243C54),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : const [],
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
