import 'dart:math' as math;

import 'package:flutter/material.dart';

/// One of the five parts of the app.
class AppTab {
  const AppTab({
    required this.route,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  /// First page of the tab.
  final String route;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The navigation of the whole app: a rounded bar that floats at the bottom of every page.
///
/// It reads its colors from the theme around it, so it follows a light or a dark one.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const _height = 62.0;
  static const _gap = 8.0;
  static const _maxWidth = 520.0;

  final List<AppTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// What a page must leave free at the bottom, with the buttons or the gesture line of the phone.
  static double spaceOn(MediaQueryData screen) =>
      screen.viewPadding.bottom + _gap + _height + _gap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        _gap,
        12,
        MediaQuery.viewPaddingOf(context).bottom + _gap,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: Material(
          color: colors.surface,
          elevation: 8,
          shadowColor: Colors.black54,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: colors.primary.withValues(alpha: 0.18)),
          ),
          clipBehavior: Clip.antiAlias,
          // The bar keeps its height: larger texts would be cut.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: SizedBox(
              height: _height,
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, tab) in tabs.indexed)
                      Expanded(
                        // A long name gets more room, and stays readable on a small phone.
                        flex: math.max(7, tab.label.length),
                        child: _TabButton(
                          tab: tab,
                          isSelected: index == selectedIndex,
                          onTap: () => onSelected(index),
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

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.isSelected,
    required this.onTap,
  });

  final AppTab tab;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = isSelected ? colors.onPrimary : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        key: ValueKey('tab-${tab.route}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? colors.primary
                : colors.primary.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(19),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isSelected ? tab.selectedIcon : tab.icon,
                size: 23,
                color: color,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tab.label,
                  maxLines: 1,
                  style: TextStyle(
                    color: color,
                    fontSize: 11.5,
                    height: 1.15,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
