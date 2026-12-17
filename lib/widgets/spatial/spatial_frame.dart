// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'spatial_surface.dart';

enum SpatialTab {
  chats(Icons.chat_bubble_outline),
  calls(Icons.phone_outlined),
  contacts(Icons.person_outline),
  settings(Icons.settings_outlined);

  const SpatialTab(this.icon);
  final IconData icon;

  String label(L10n l) => switch (this) {
    chats => l.chats,
    calls => l.spatialCalls,
    contacts => l.spatialContacts,
    settings => l.settings,
  };

  String get location => switch (this) {
    chats => '/rooms',
    settings => '/rooms/settings',
    _ => '/rooms?tab=$name',
  };

  static SpatialTab fromUri(Uri uri) => switch (uri.queryParameters['tab']) {
    'calls' => calls,
    'contacts' => contacts,
    _ => chats,
  };
}

class SpatialFrame extends StatelessWidget {
  const SpatialFrame({
    required this.tab,
    required this.body,
    this.header,
    this.action,
    this.searching = false,
    super.key,
  });
  final SpatialTab tab;
  final Widget body;
  final Widget? header;
  final Widget? action;
  final bool searching;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth;
        final inset = SpatialTokens.outerInset(width);
        final gap = SpatialTokens.spacing(width);
        final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
        final hideNav = searching || keyboard || bounds.maxHeight < 250;
        return Padding(
          padding: EdgeInsets.all(inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: bounds.maxHeight * .58),
                child: SpatialSurface(
                  radius: 26,
                  tint: SpatialTokens.header,
                  sigma: 10,
                  child: SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsets.fromLTRB(17, 10, 17, 5),
                    child:
                        header ??
                        Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Text(
                                  tab.label(L10n.of(context)),
                                  style: SpatialTokens.heading,
                                ),
                              ),
                            ),
                            ?action,
                          ],
                        ),
                  ),
                ),
              ),
              Expanded(
                child: SpatialSurface(
                  tint: tab == SpatialTab.settings
                      ? SpatialTokens.settings
                      : SpatialTokens.panel,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: body,
                ),
              ),
              if (!hideNav)
                SpatialSurface(
                  radius: 30,
                  tint: SpatialTokens.navigation,
                  sigma: 11,
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    spacing: 2,
                    children: [
                      for (final item in SpatialTab.values)
                        Expanded(child: _Destination(item, tab == item)),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _Destination extends StatelessWidget {
  const _Destination(this.item, this.selected);
  final SpatialTab item;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = item.label(L10n.of(context));
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    final radius = BorderRadius.circular(22);
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: () => context.go(item.location),
      child: Material(
        color: selected
            ? theme.colorScheme.brightness == Brightness.light
                  ? Colors.white
                  : theme.colorScheme.surface
            : Colors.transparent,
        borderRadius: radius,
        elevation: selected ? 2 : 0,
        shadowColor: const Color(0x3534455B),
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.go(item.location),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 3,
              children: [
                Icon(item.icon, color: color, size: 24),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
