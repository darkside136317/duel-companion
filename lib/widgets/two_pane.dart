import 'package:flutter/material.dart';

import 'common.dart';

/// Opens [page] beside the list that [context] is in when there is room for
/// both, and otherwise over the whole screen. [item] is what the list marks as
/// open.
void openPage(BuildContext context, Widget page, {Object? item}) {
  FocusManager.instance.primaryFocus?.unfocus();
  final scope = context.getInheritedWidgetOfExactType<_PaneScope>();
  if (scope != null && scope.wide) {
    scope.show(page, item);
  } else {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }
}

/// Whether [item] is open beside the list that [context] is in.
bool isOpenBeside(BuildContext context, Object item) {
  final scope = context.dependOnInheritedWidgetOfExactType<_PaneScope>();
  return scope != null && scope.wide && scope.item == item;
}

/// A list, and on wide screens what was opened from it next to it.
class TwoPane extends StatefulWidget {
  const TwoPane({
    super.key,
    required this.list,
    required this.hint,
    required this.icon,
  });
  final Widget list;

  /// Shown beside the list until something is opened.
  final String hint;
  final IconData icon;

  static const minWidth = 840.0;

  @override
  State<TwoPane> createState() => _TwoPaneState();
}

class _TwoPaneState extends State<TwoPane> {
  final _navigator = GlobalKey<NavigatorState>();
  Widget? _page;
  Object? _item;

  void _show(Widget page, Object? item) {
    setState(() {
      _page = page;
      _item = item;
    });
    _navigator.currentState?.pushAndRemoveUntil(_route(), (_) => false);
  }

  Route<void> _route() => PageRouteBuilder<void>(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) =>
        _page ?? Scaffold(body: EmptyMessage(widget.hint, icon: widget.icon)),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final wide = size.maxWidth >= TwoPane.minWidth;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            // Keeps what was typed when the window changes its size.
            key: const ValueKey('list'),
            width: wide ? (size.maxWidth * 0.4).clamp(360, 480) : size.maxWidth,
            child: _PaneScope(
              wide: wide,
              item: _item,
              show: _show,
              child: widget.list,
            ),
          ),
          if (wide) ...[
            const VerticalDivider(width: 1),
            Expanded(
              child: NavigatorPopHandler(
                // Tabs that are out of sight must not answer the back button.
                enabled: Visibility.of(context),
                onPopWithResult: (_) => _navigator.currentState?.maybePop(),
                child: ClipRect(
                  child: Navigator(
                    key: _navigator,
                    onGenerateInitialRoutes: (_, _) => [_route()],
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _PaneScope extends InheritedWidget {
  const _PaneScope({
    required this.wide,
    required this.item,
    required this.show,
    required super.child,
  });
  final bool wide;
  final Object? item;
  final void Function(Widget page, Object? item) show;

  @override
  bool updateShouldNotify(_PaneScope old) =>
      wide != old.wide || item != old.item;
}
