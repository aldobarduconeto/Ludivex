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
                  ? const Color(0xFF0D1018).withValues(alpha: 0.94)
                  : const Color(0xFFF1F2F6).withValues(alpha: 0.92),
              border: BorderDirectional(
                end: BorderSide(
                  color: isDark
                      ? const Color(0xFF1E2433)
                      : Colors.black.withValues(alpha: 0.08),
                  width: 1,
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
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          padding: const EdgeInsets.all(3.5),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colors.primary.withValues(alpha: 0.30),
                                colors.secondary.withValues(alpha: 0.15),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.45),
                            ),
                            boxShadow: isDark
                                ? [
                                    BoxShadow(
                                      color: colors.primary.withValues(alpha: 0.25),
                                      blurRadius: 10,
                                      spreadRadius: -1,
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: Image.asset(
                              'assets/branding/app_icon.png',
                              cacheWidth: 80,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'LUDIVEX',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.0,
                                  fontSize: 13,
                                ),
                              ),
                              Row(
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'HUB ONLINE',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                      color: isDark
                                          ? const Color(0xFF10B981)
                                          : const Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
                        gradient: LinearGradient(
                          colors: [
                            colors.primary,
                            const Color(0xFF7C3AED),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: isDark ? 0.35 : 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shadowColor: Colors.transparent,
                          minimumSize: const Size(double.infinity, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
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
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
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
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final activeGradient = LinearGradient(
      colors: isDark
          ? [
              colors.primary.withValues(alpha: 0.22),
              colors.primary.withValues(alpha: 0.06),
            ]
          : [
              colors.primary.withValues(alpha: 0.14),
              colors.primary.withValues(alpha: 0.04),
            ],
    );

    final activeTextColor = isDark ? Colors.white : colors.primary;
    final inactiveTextColor = isDark
        ? const Color(0xFF9EA3B5)
        : const Color(0xFF565B67);
    final activeIconColor = isDark ? colors.primary : colors.primary;
    final inactiveIconColor = iconColor ??
        (isDark ? const Color(0xFF7E8497) : const Color(0xFF7E8497));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: selected ? activeGradient : null,
          border: selected
              ? Border.all(
                  color: colors.primary.withValues(alpha: isDark ? 0.35 : 0.20),
                  width: 1,
                )
              : Border.all(color: Colors.transparent, width: 1),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            hoverColor: colors.primary.withValues(alpha: isDark ? 0.08 : 0.05),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: dense ? 6.5 : 8.5,
              ),
              child: Row(
                children: [
                  if (selected && !dense) ...[
                    Container(
                      width: 3.5,
                      height: 16,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(3),
                        boxShadow: isDark
                            ? [
                                BoxShadow(
                                  color: colors.primary.withValues(alpha: 0.7),
                                  blurRadius: 6,
                                  spreadRadius: 0.5,
                                ),
                              ]
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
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
                        fontSize: dense ? 12.5 : 13.5,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
      ),
    );
  }
}
