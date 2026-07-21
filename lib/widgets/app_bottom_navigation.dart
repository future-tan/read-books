import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';

const _navigationAnimationDuration = Duration(milliseconds: 260);

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onSelected,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        systemNavigationBarColor: AppColors.paperRaised,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ColoredBox(
        color: AppColors.paperRaised,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 4),
          child: SizedBox(
            height: 62,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / 2;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      key: const ValueKey('bottom-nav-capsule'),
                      duration: _navigationAnimationDuration,
                      curve: Curves.easeInOutCubic,
                      left: currentIndex * itemWidth + 12,
                      top: 7,
                      width: itemWidth - 24,
                      height: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.readingPaper,
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _NavigationItem(
                            key: const ValueKey('bottom-nav-bookshelf'),
                            selected: currentIndex == 0,
                            label: '书架',
                            icon: Icons.auto_stories_outlined,
                            selectedIcon: Icons.auto_stories_rounded,
                            onTap: () {
                              if (currentIndex != 0) onSelected(0);
                            },
                          ),
                        ),
                        Expanded(
                          child: _NavigationItem(
                            key: const ValueKey('bottom-nav-settings'),
                            selected: currentIndex == 1,
                            label: '设置',
                            icon: Icons.tune_outlined,
                            selectedIcon: Icons.tune_rounded,
                            onTap: () {
                              if (currentIndex != 1) onSelected(1);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    super.key,
    required this.selected,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.amberDark : AppColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                selected ? selectedIcon : icon,
                key: ValueKey(selected),
                size: 22,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}
