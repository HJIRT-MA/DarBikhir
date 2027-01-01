import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Tells a page whether its tab is the one on the screen: the others stay alive behind it.
class TabScope extends InheritedWidget {
  const TabScope({
    super.key,
    required this.isActive,
    required this.changes,
    required super.child,
  });

  final bool isActive;

  /// How many times the app has sent something to the server.
  final ValueListenable<int> changes;

  /// True as well for a page outside the tabs.
  static bool isActiveIn(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TabScope>()?.isActive ?? true;

  @override
  bool updateShouldNotify(TabScope oldWidget) =>
      isActive != oldWidget.isActive || changes != oldWidget.changes;
}

/// Reads a page again when the member comes back to its tab after a change made in another one.
/// Without any change, the page stays exactly as it was left.
class RefreshOnReturn extends StatefulWidget {
  const RefreshOnReturn({
    super.key,
    required this.onReturn,
    required this.child,
  });

  final VoidCallback onReturn;
  final Widget child;

  @override
  State<RefreshOnReturn> createState() => _RefreshOnReturnState();
}

class _RefreshOnReturnState extends State<RefreshOnReturn> {
  /// Number of changes when the tab was left, or null while it is on the screen.
  int? _changesWhenLeft;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context.dependOnInheritedWidgetOfExactType<TabScope>();
    if (scope == null) return;
    final before = _changesWhenLeft;
    _changesWhenLeft = scope.isActive ? null : before ?? scope.changes.value;
    if (scope.isActive && before != null && before != scope.changes.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onReturn();
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
