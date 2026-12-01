import 'package:flutter/material.dart';

import '../models/platform.dart';
import '../models/sale_campaign.dart';

class SaleBanner extends StatelessWidget {
  const SaleBanner({super.key, required this.campaign, required this.onTap});

  final SaleCampaign campaign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final platform = campaign.platform;
    final image = campaign.imageUrl;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF101420) : colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? platform.tint.withValues(alpha: 0.28)
              : colors.outlineVariant.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: platform.tint.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: platform.tint.withValues(alpha: 0.15),
          highlightColor: platform.tint.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (image != null)
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: platform.tint.withValues(alpha: 0.35),
                        width: 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.network(
                      image,
                      fit: BoxFit.cover,
                      cacheWidth: 150,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => Container(
                        color: platform.tint.withValues(alpha: 0.12),
                        alignment: Alignment.center,
                        child: Icon(
                          platform.icon,
                          color: platform.tint,
                          size: 24,
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: platform.tint.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: platform.tint.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      platform.icon,
                      color: platform.tint,
                      size: 22,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            platform.icon,
                            size: 13,
                            color: platform.tint,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              platform.label.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: platform.tint,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        campaign.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isDark
                        ? platform.tint.withValues(alpha: 0.12)
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.arrow_outward_rounded,
                    size: 15,
                    color: isDark ? platform.tint : colors.onSurfaceVariant,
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
