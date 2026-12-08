import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/amit_bhondu_buddy.dart';
import '../ai/amayra_ai_screen.dart';
import '../games/games_screen.dart';
import '../memories/memories_screen.dart';
import '../settings/settings_screen.dart';
import '../social/social_screen.dart';
import 'bento_home_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  void _setTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    final pages = [
      BentoHomeScreen(onNavigateTab: _setTab),
      const AmayraAiScreen(),
      const MemoriesScreen(),
      const SocialScreen(),
      const GamesScreen(),
      const SettingsScreen(),
    ];

    return ObsidianScaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: pages,
          ),
          const AmitBhonduOverlay(),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 66,
              decoration: BoxDecoration(
                color: AppColors.glassFill,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: AppColors.glassBorder, width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavItem(
                    icon: CupertinoIcons.square_grid_2x2,
                    label: 'Home',
                    selected: _currentIndex == 0,
                    accent: primary,
                    onTap: () => _setTab(0),
                  ),
                  _NavItem(
                    icon: CupertinoIcons.sparkles,
                    label: 'AMAYRA',
                    selected: _currentIndex == 1,
                    accent: primary,
                    onTap: () => _setTab(1),
                  ),
                  _NavItem(
                    icon: CupertinoIcons.heart_fill,
                    label: 'Vault',
                    selected: _currentIndex == 2,
                    accent: primary,
                    onTap: () => _setTab(2),
                  ),
                  _NavItem(
                    icon: CupertinoIcons.chat_bubble_2,
                    label: 'Social',
                    selected: _currentIndex == 3,
                    accent: primary,
                    onTap: () => _setTab(3),
                  ),
                  _NavItem(
                    icon: CupertinoIcons.game_controller,
                    label: 'Games',
                    selected: _currentIndex == 4,
                    accent: primary,
                    onTap: () => _setTab(4),
                  ),
                  _NavItem(
                    icon: CupertinoIcons.slider_horizontal_3,
                    label: 'Studio',
                    selected: _currentIndex == 5,
                    accent: primary,
                    onTap: () => _setTab(5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 19,
              color: selected ? accent : AppColors.textSecondary,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
