// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'spatial_glyph.dart';
import 'spatial_motion.dart';
import 'spatial_surface.dart';

enum SpatialTab {
  chats(SpatialSymbol.chats),
  calls(SpatialSymbol.calls),
  contacts(SpatialSymbol.contacts),
  settings(SpatialSymbol.settings);

  const SpatialTab(this.symbol);
  final SpatialSymbol symbol;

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

/// Own the selection above both the rooms and settings navigators. Neither
/// the page content nor its semantics tree rebuilds on animation ticks.
class SpatialTabHost extends StatefulWidget {
  const SpatialTabHost({required this.tab, required this.child, super.key});
  final SpatialTab tab;
  final Widget child;
  @override
  State<SpatialTabHost> createState() => _SpatialTabHostState();
}

class _SpatialTabHostState extends State<SpatialTabHost>
    with SingleTickerProviderStateMixin {
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.tab.index.toDouble(),
  );

  @override
  void didUpdateWidget(SpatialTabHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tab != oldWidget.tab) {
      _position.animateTo(
        widget.tab.index.toDouble(),
        duration: SpatialMotion.time(context, SpatialMotion.selection),
        curve: SpatialMotion.change,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (SpatialMotion.reduced(context)) {
      _position.value = widget.tab.index.toDouble();
    }
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class SpatialFrame extends StatelessWidget {
  const SpatialFrame({
    required this.tab,
    required this.body,
    this.header,
    this.action,
    this.searching = false,
    this.contentIdentity,
    super.key,
  });
  final SpatialTab tab;
  final Widget body;
  final Widget? header;
  final Widget? action;
  final bool searching;
  final Object? contentIdentity;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: searching,
    child: LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth;
        final inset = SpatialTokens.outerInset(width);
        final gap = SpatialTokens.spacing(width);

        return Padding(
          padding: EdgeInsets.fromLTRB(
            inset,
            inset,
            inset,
            searching ? inset : gap,
          ),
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
                  child: SpatialArrival(
                    fadeFrom: .8,
                    distance: 0,
                    child: SingleChildScrollView(
                      primary: false,
                      padding: header == null
                          ? const EdgeInsets.fromLTRB(18, 11, 18, 6)
                          : const EdgeInsets.fromLTRB(18, 9, 18, 4),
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
              ),
              Expanded(
                child: SpatialSurface(
                  tint: tab == SpatialTab.settings
                      ? SpatialTokens.settings
                      : SpatialTokens.panel,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: SpatialArrival(identity: contentIdentity, child: body),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Keep floating snack bars above the tab strip, including security warnings.
class SpatialNavigation extends StatelessWidget {
  const SpatialNavigation(this.tab, {super.key});
  final SpatialTab tab;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.viewInsetsOf(context).bottom > 0 ||
        MediaQuery.sizeOf(context).height < 250) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final inset = SpatialTokens.outerInset(bounds.maxWidth);
          return Padding(
            padding: EdgeInsets.fromLTRB(inset, 0, inset, inset),
            child: SpatialSurface(
              radius: 30,
              tint: SpatialTokens.navigation,
              sigma: 11,
              padding: const EdgeInsets.all(7),
              child: _TabStrip(tab),
            ),
          );
        },
      ),
    );
  }
}

class _TabStrip extends StatelessWidget {
  const _TabStrip(this.tab);
  final SpatialTab tab;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final position =
        context.findAncestorStateOfType<_SpatialTabHostState>()?._position ??
        AlwaysStoppedAnimation(tab.index.toDouble());
    const gap = 2.0;
    const items = SpatialTab.values;
    return LayoutBuilder(
      builder: (context, bounds) {
        final stride = (bounds.maxWidth + gap) / items.length;
        return Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: position,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.brightness == Brightness.light
                        ? Colors.white
                        : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1534455B),
                        offset: Offset(0, 3),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                ),
                builder: (_, child) => Align(
                  alignment: AlignmentDirectional(
                    -1 + 2 * position.value / (items.length - 1),
                    0,
                  ),
                  child: SizedBox(
                    width: stride - gap,
                    height: double.infinity,
                    child: child,
                  ),
                ),
              ),
            ),
            Row(
              spacing: gap,
              children: [
                for (final item in items)
                  Expanded(child: _Destination(item, tab == item)),
              ],
            ),
          ],
        );
      },
    );
  }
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
    void activate() {
      if (selected) return;
      SpatialMotion.feedback(context);
      context.go(item.location);
    }

    return Semantics(
      key: ValueKey(item),
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: activate,
      child: SpatialPress(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            enableFeedback: false,
            borderRadius: BorderRadius.circular(22),
            onTap: activate,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: color),
                duration: SpatialMotion.time(context, SpatialMotion.selection),
                builder: (_, value, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 3,
                  children: [
                    SpatialGlyph(item.symbol, color: value),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.18,
                        color: value,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
