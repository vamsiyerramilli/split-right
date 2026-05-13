import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/theme.dart';
import 'glass_container.dart';

class V2NavDestination {
  const V2NavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class V2NavBar extends StatelessWidget {
  const V2NavBar({
    super.key,
    required this.destinations,
    required this.currentIndex,
    required this.onChanged,
  });
  final List<V2NavDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: GlassContainer(
            borderRadius: 0,
            child: const SizedBox.expand(),
          ),
        ),
        NavigationBar(
          backgroundColor: Colors.transparent,
          indicatorColor:
              isDark ? AppColors.darkHighlights : context.appHighlights,
          selectedIndex: currentIndex,
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            onChanged(i);
          },
          destinations: destinations
              .map(
                (d) => NavigationDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: d.label,
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}
