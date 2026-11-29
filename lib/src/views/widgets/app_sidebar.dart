import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';

import '../../models/platform.dart';
import 'app_navigation.dart';
import 'desktop_top_bar.dart';

class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.onNavigate,
    required this.stores,
    required this.onStore,
    required this.onAdd,
    this.activeStore,
  });

  final int selectedIndex;
  final ValueChanged<int> onNavigate;
  final ValueChanged<GamePlatform> onStore;
  final List<GamePlatform> stores;
  final GamePlatform? activeStore;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    const navigation = [
      (0, Icons.explore_outlined, Icons.explore_rounded, 'Descobrir'),
      (
        1,
        Icons.favorite_outline_rounded,
        Icons.favorite_rounded,
        'Lista de desejos',
      ),
      (
        3,
        Icons.sports_esports_outlined,
        Icons.sports_esports_rounded,
        'Biblioteca',
      ),
      (
        newsTabIndex,
        Icons.newspaper_outlined,
        Icons.newspaper_rounded,
        'Notícias',
      ),
      (
        devicesTabIndex,
        Icons.devices_other_outlined,
        Icons.devices_other_rounded,
        'Dispositivos',
      ),
      (2, Icons.tune_rounded, Icons.tune_rounded, 'Configurações'),
    ];

    return SizedBox(
      width: 216,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF161820).withValues(alpha: 0.88)
                  : const Color(0xFFF1F1F4).withValues(alpha: 0.90),
              border: BorderDirectional(
                end: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.09),
                  width: 0.8,
                ),
              ),
            ),
            child: SafeArea(
              top: !hasDesktopTopBar,
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.28),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.asset(
                              'assets/branding/app_icon.png',
                              cacheWidth: 80,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Ludivex',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                      children: [
                        for (final (index, icon, activeIcon, label) in navigation)
                          _SidebarNavItem(
                            label: label,
                            icon: selectedIndex == index ? activeIcon : icon,
                            selected: selectedIndex == index,
                            onTap: () => onNavigate(index),
                          ),
                        if (stores.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
                            child: Divider(
                              height: 1,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.07)
                                  : Colors.black.withValues(alpha: 0.08),
                            ),
                          ),
                          Theme(
                            data: theme.copyWith(
                              dividerColor: Colors.transparent,
                            ),
                            child: ExpansionTile(
                              key: const PageStorageKey('sidebar-stores'),
                              initiallyExpanded: activeStore != null,
                              tilePadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              childrenPadding: const EdgeInsets.only(bottom: 2),
                              leading: Icon(
                                Icons.storefront_outlined,
                                size: 17,
                                color: colors.onSurfaceVariant,
                              ),
                              title: Text(
                                'Lojas',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              children: [
                                for (final store in stores)
                                  _SidebarNavItem(
                                    label: store.label,
                                    icon: store.icon,
                                    iconColor: store.tint,
                                    selected:
                                        selectedIndex == 0 &&
                                        activeStore == store,
                                    dense: true,
                                    onTap: () => onStore(store),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: 0.16),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(double.infinity, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        onPressed: onAdd,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_rounded, size: 16),
                            SizedBox(width: 6),
                            Text(
                              'Adicionar jogo',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.iconColor,
    this.dense = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color? iconColor;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final activeBg = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);
    final activeTextColor = isDark ? Colors.white : const Color(0xFF1D1D1F);
    final inactiveTextColor = isDark
        ? const Color(0xFFA1A1A6)
        : const Color(0xFF6E6E73);
    final activeIconColor = isDark ? Colors.white : const Color(0xFF1D1D1F);
    final inactiveIconColor = iconColor ??
        (isDark ? const Color(0xFF86868B) : const Color(0xFF86868B));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Material(
        color: selected ? activeBg : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          hoverColor: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.04),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: dense ? 6 : 7.5,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: dense ? 16 : 18,
                  color: selected ? activeIconColor : inactiveIconColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: '-apple-system',
                      fontSize: dense ? 12.5 : 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      letterSpacing: -0.2,
                      color: selected ? activeTextColor : inactiveTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
