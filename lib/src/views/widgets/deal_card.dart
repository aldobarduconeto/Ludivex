import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/game_deal.dart';
import '../../models/platform.dart';
import 'price_comparison_dialog.dart';

Future<void> openStore(BuildContext context, GameDeal deal) =>
    openStoreLink(context, deal.platform, deal.storeUrl);

Future<void> openStoreLink(
  BuildContext context,
  GamePlatform platform,
  String? url,
) async {
  final uri = Uri.tryParse(url ?? '');
  final hosts = switch (platform) {
    GamePlatform.playstation => ['store.playstation.com'],
    GamePlatform.xbox => ['www.xbox.com', 'www.microsoft.com', 'xbox.com'],
    GamePlatform.steam => ['store.steampowered.com'],
    GamePlatform.epic => ['store.epicgames.com'],
    GamePlatform.nuuvem => ['www.nuuvem.com', 'nuuvem.com'],
    GamePlatform.ubisoft => ['store.ubisoft.com'],
    GamePlatform.ea => ['www.ea.com', 'ea.com'],
    GamePlatform.nintendo => ['www.nintendo.com', 'nintendo.com'],
  };
  var opened = false;
  if (uri != null && uri.scheme == 'https' && hosts.contains(uri.host)) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Não foi possível abrir o endereço oficial desta oferta.',
        ),
      ),
    );
  }
}

String _formatExpiry(DateTime expiresAt) {
  final now = DateTime.now().toUtc();
  final diff = expiresAt.toUtc().difference(now);
  if (diff.isNegative) return 'Encerrado';
  if (diff.inHours < 1) return '${diff.inMinutes}m restantes';
  if (diff.inHours < 24) return '${diff.inHours}h restantes';
  if (diff.inDays == 1) return 'Termina amanhã';
  return 'Termina em ${diff.inDays}d';
}

class DealCard extends StatefulWidget {
  const DealCard({
    super.key,
    required this.deal,
    required this.saved,
    required this.onToggle,
    this.compact = false,
    this.current = true,
  });
  final GameDeal deal;
  final bool saved, compact, current;
  final VoidCallback onToggle;
  @override
  State<DealCard> createState() => _DealCardState();
}

class _DealCardState extends State<DealCard> {
  Future<void> _shareDeal(BuildContext context, GameDeal deal) async {
    final savingsText = deal.discount > 0 ? ' (${deal.discount}% OFF)' : '';
    final priceText = (deal.isFree || deal.discount >= 100)
        ? '100% GRÁTIS'
        : deal.formattedPrice;
    final text =
        '🎮 *${deal.title}* por apenas *$priceText*$savingsText na ${deal.platform.label}!\n${deal.storeUrl ?? ''}\n(Compartilhado via Ludivex)';
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Oferta de "${deal.title}" copiada para compartilhar!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final deal = widget.deal;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unknown = deal.sourceLabel == 'Aguardando atualização do preço';
    final free = deal.isFree || deal.discount >= 100;
    final image = deal.imageUrl;
    final original =
        !unknown && deal.originalPrice > 0 && (free || deal.discount > 0);
    final expiry = deal.expiresAt;
    final canOpen = deal.storeUrl != null;
    final storeText = [
      deal.platform.label,
      if (deal.platform == GamePlatform.xbox) deal.xboxCompatibility.label,
    ].join(' · ');
    final fallback = Center(
      child: Icon(deal.platform.icon, size: 36, color: colors.onSurfaceVariant),
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: canOpen ? () => openStore(context, deal) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: widget.compact ? 88 : 140,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: colors.surfaceContainerHighest,
                    child: image == null
                        ? fallback
                        : Image.network(
                            image,
                            fit: BoxFit.cover,
                            cacheWidth: 640,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => fallback,
                          ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.10),
                            Colors.black.withValues(alpha: 0.65),
                          ],
                          stops: const [0.35, 0.70, 1.0],
                        ),
                      ),
                    ),
                  ),
                  if (!unknown && (free || deal.discount > 0))
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          gradient: free
                              ? const LinearGradient(
                                  colors: [Color(0xFF00E5FF), Color(0xFF0284C7)],
                                )
                              : deal.discount >= 70
                                  ? const LinearGradient(
                                      colors: [Color(0xFF10B981), Color(0xFF059669)],
                                    )
                                  : LinearGradient(
                                      colors: [
                                        colors.primary,
                                        const Color(0xFF7C3AED),
                                      ],
                                    ),
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: [
                            BoxShadow(
                              color: (free
                                      ? const Color(0xFF00E5FF)
                                      : (deal.discount >= 70
                                          ? const Color(0xFF10B981)
                                          : colors.primary))
                                  .withValues(alpha: 0.45),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          free ? 'GRÁTIS' : '−${deal.discount}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 11.5,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton.filledTonal(
                      tooltip: widget.saved
                          ? 'Remover da lista'
                          : 'Acompanhar preço',
                      onPressed: widget.onToggle,
                      style: IconButton.styleFrom(
                        backgroundColor: colors.surface.withValues(alpha: 0.85),
                        foregroundColor: widget.saved
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                      icon: Icon(
                        widget.saved
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deal.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(deal.platform.icon, size: 13, color: deal.platform.tint),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            storeText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.onSurfaceVariant,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!widget.current || deal.isExpired || expiry != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        !widget.current || deal.isExpired
                            ? 'Último preço visto'
                            : _formatExpiry(expiry!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          color: deal.isExpired
                              ? const Color(0xFFEF4444)
                              : colors.onSurfaceVariant.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (original)
                                Text(
                                  deal.formattedOriginalPrice,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                    decoration: TextDecoration.lineThrough,
                                    decorationColor: const Color(0xFFEF4444).withValues(alpha: 0.7),
                                    color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                                  ),
                                ),
                              Text(
                                unknown
                                    ? 'Aguardando preço'
                                    : free
                                    ? 'GRÁTIS'
                                    : deal.formattedPrice,
                                maxLines: unknown ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: free
                                      ? const Color(0xFF00E5FF)
                                      : (deal.discount >= 50
                                          ? const Color(0xFF34D399)
                                          : colors.onSurface),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Comparar preços em outras lojas',
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                          icon: const Icon(Icons.compare_arrows_rounded, size: 18),
                          onPressed: () => PriceComparisonDialog.show(
                            context,
                            title: deal.title,
                            initialDeal: deal,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Compartilhar oferta',
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                          icon: const Icon(Icons.share_outlined, size: 17),
                          onPressed: () => _shareDeal(context, deal),
                        ),
                        IconButton(
                          tooltip: 'Ver oferta na loja',
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                          onPressed: canOpen
                              ? () => openStore(context, deal)
                              : null,
                          icon: const Icon(
                            Icons.arrow_outward_rounded,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
