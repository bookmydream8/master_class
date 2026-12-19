import 'package:flutter/material.dart';

import 'app_surfaces.dart';
import 'app_icons.dart';

/// Lets a pushed page send the person back to a Home tab.
class AppTabs {
  static void Function(int index)? go;
}

/// The same Home, Classes, Masters, and Profile bar used on the main board.
class AppFooter extends StatelessWidget {
  const AppFooter({super.key, this.selected = 0});

  /// 0 Home, 1 Classes, 2 Masters, 3 Profile.
  final int selected;

  @override
  Widget build(BuildContext context) {
    final index = selected < 0 ? 0 : (selected > 3 ? 3 : selected);
    return AppBottomSurface(
      child: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (choice) {
          if (choice == index && choice == 2) return;
          Navigator.of(context).popUntil((route) => route.isFirst);
          AppTabs.go?.call(choice);
        },
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(AppIcons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(AppIcons.classes),
            label: 'Classes',
          ),
          NavigationDestination(
            icon: Icon(Icons.workspace_premium_outlined),
            selectedIcon: Icon(AppIcons.masters),
            label: 'Masters',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(AppIcons.profile),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
