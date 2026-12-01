import 'package:flutter/material.dart';

import '../../models/game_deal.dart';
import '../../models/platform.dart';

class DiscoveryHero extends StatelessWidget {
  const DiscoveryHero({
    super.key,
    required this.offerCount,
    required this.onExplore,
    required this.onRefresh,
    required this.onAdd,
    this.featured,
  });

  final int offerCount;
  final GameDeal? featured;
  final VoidCallback onExplore, onAdd;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final offer = featured;
    final image = offer?.imageUrl;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= 660 &&
            MediaQuery.textScalerOf(context).scale(16) <= 21;

        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colors.secondary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: colors.secondary.withValues(alpha: 0.7),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Descobrir',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF141926)
                        : colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF222B3D)
                          : colors.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    '$offerCount OFERTAS EM DESTAQUE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      fontSize: 10.5,
                      color: isDark
                          ? colors.primary.withValues(alpha: 0.9)
                          : colors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );

        final actions = Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: 'Atualizar ofertas',
              onPressed: onRefresh,
              style: IconButton.styleFrom(
                backgroundColor: isDark
                    ? const Color(0xFF141926)
                    : colors.surfaceContainerHigh,
                foregroundColor: colors.onSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: isDark
                        ? const Color(0xFF222B3D)
                        : colors.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
            ),
            OutlinedButton.icon(
              onPressed: onAdd,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                side: BorderSide(
                  color: isDark
                      ? colors.primary.withValues(alpha: 0.4)
                      : colors.primary.withValues(alpha: 0.5),
                ),
                foregroundColor: colors.onSurface,
              ),
              icon: Icon(Icons.add_rounded, size: 18, color: colors.primary),
              label: const Text(
                'Adicionar à lista',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        );

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: heading),
                    actions,
                  ],
                )
              else ...[
                heading,
                const SizedBox(height: 10),
                actions,
              ],
              if (offer != null) ...[
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF101422) : colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? colors.primary.withValues(alpha: 0.35)
                          : colors.outlineVariant.withValues(alpha: 0.5),
                      width: 1.2,
                    ),
                    boxShadow: isDark
                        ? [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onExplore,
                      splashColor: colors.primary.withValues(alpha: 0.12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            if (image != null)
                              Container(
                                width: 84,
                                height: 56,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF283145)
                                        : colors.outlineVariant.withValues(alpha: 0.4),
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.network(
                                  image,
                                  fit: BoxFit.cover,
                                  cacheWidth: 252,
                                  excludeFromSemantics: true,
                                  errorBuilder: (_, _, _) => Container(
                                    color: colors.surfaceContainerHighest,
                                    child: Icon(
                                      Icons.sports_esports_rounded,
                                      color: colors.primary,
                                    ),
                                  ),
                                ),
                              )
                            else
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: colors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.local_fire_department_rounded,
                                  color: colors.primary,
                                  size: 28,
                                ),
                              ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.primary.withValues(alpha: 0.18),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          'DESTAQUE',
                                          style: TextStyle(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 9.5,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          offer.platform.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelSmall?.copyWith(
                                            color: colors.onSurfaceVariant,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    offer.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      if (offer.discount > 0) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF10B981)
                                                .withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            '-${offer.discount}%',
                                            style: const TextStyle(
                                              color: Color(0xFF34D399),
                                              fontWeight: FontWeight.w900,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      if (offer.originalPrice > 0 &&
                                          offer.discount > 0) ...[
                                        Text(
                                          offer.formattedOriginalPrice,
                                          style: TextStyle(
                                            decoration: TextDecoration.lineThrough,
                                            color: const Color(0xFFEF4444)
                                                .withValues(alpha: 0.8),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Text(
                                        offer.isFree ? 'GRÁTIS' : offer.formattedPrice,
                                        style: TextStyle(
                                          color: offer.isFree
                                              ? const Color(0xFF00E5FF)
                                              : (offer.discount >= 50
                                                  ? const Color(0xFF34D399)
                                                  : colors.onSurface),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? colors.primary.withValues(alpha: 0.12)
                                    : colors.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: colors.primary.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Ver ofertas',
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.arrow_downward_rounded,
                                    size: 14,
                                    color: colors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
