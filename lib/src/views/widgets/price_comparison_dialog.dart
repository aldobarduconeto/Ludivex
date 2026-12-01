import 'dart:async';
import 'package:flutter/material.dart';

import '../../models/game_deal.dart';
import '../../models/platform.dart';
import '../../services/deals_api.dart';
import 'app_preferences.dart';
import 'deal_card.dart';

class PriceComparisonDialog extends StatefulWidget {
  const PriceComparisonDialog({
    super.key,
    required this.title,
    this.initialDeal,
    this.api,
  });

  final String title;
  final GameDeal? initialDeal;
  final DealsApi? api;

  static void show(
    BuildContext context, {
    required String title,
    GameDeal? initialDeal,
    DealsApi? api,
  }) {
    showDialog<void>(
      context: context,
      builder: (_) => PriceComparisonDialog(
        title: title,
        initialDeal: initialDeal,
        api: api,
      ),
    );
  }

  @override
  State<PriceComparisonDialog> createState() => _PriceComparisonDialogState();
}

class _PriceComparisonDialogState extends State<PriceComparisonDialog> {
  late final TextEditingController _queryController;
  final Map<String, GameDeal> _foundDeals = {};
  bool _loading = false;
  String? _error;

  static String cleanTitle(String raw) {
    return raw
        .replaceAll(RegExp(r'\s*[\(\[].*?[\)\]]'), '')
        .replaceAll(
          RegExp(
            r'\b(Standard|Deluxe|Gold|Ultimate|Complete|Special|Digital|Game of the Year|GOTY|Definitive|Remastered|Enhanced)\s*(Edition|Version)?\b',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'[:\-–—].*$'), '')
        .trim();
  }

  @override
  void initState() {
    super.initState();
    final clean = cleanTitle(widget.title);
    _queryController = TextEditingController(text: clean.isNotEmpty ? clean : widget.title);
    if (widget.initialDeal != null) {
      _foundDeals[widget.initialDeal!.id] = widget.initialDeal!;
    }
    _search();
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    final api = widget.api ?? DealsApi.instance;

    // First search in memory fresh deals
    final queryLower = query.toLowerCase();
    for (final deal in api.freshDeals) {
      if (!deal.isExpired &&
          (deal.title.toLowerCase().contains(queryLower) ||
              queryLower.contains(deal.title.toLowerCase()))) {
        _foundDeals[deal.id] = deal;
      }
    }

    try {
      final stores = AppPreferences.instance.platforms.isNotEmpty
          ? AppPreferences.instance.platforms
          : GamePlatform.values.toSet();
      final results = await api.search(query, stores).timeout(
        const Duration(seconds: 12),
        onTimeout: () => const [],
      );
      if (mounted) {
        setState(() {
          for (final deal in results) {
            if (!deal.isExpired) {
              _foundDeals[deal.id] = deal;
            }
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Algumas lojas não puderam ser consultadas no momento.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final deals = _foundDeals.values.toList();

    // Sort by price ascending
    deals.sort((a, b) => a.currentPrice.compareTo(b.currentPrice));
    final lowestPrice = deals.isNotEmpty ? deals.first.currentPrice : null;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 660),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Bar
              Row(
                children: [
                  Icon(
                    Icons.compare_arrows_rounded,
                    size: 22,
                    color: c.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Comparador de Preços',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'Compare ofertas em diferentes lojas e economize',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Fechar',
                    style: IconButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Search bar to adjust or refine
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _queryController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Nome do jogo...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    onPressed: _loading ? null : _search,
                    icon: _loading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Buscar'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(fontSize: 12, color: c.error),
                  ),
                ),

              // Results header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${deals.length} ${deals.length == 1 ? 'oferta encontrada' : 'ofertas encontradas'}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: c.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (lowestPrice != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF34D399).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 13,
                            color: Color(0xFF34D399),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Melhor preço: ${deals.first.formattedPrice}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF34D399),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Deals list
              Expanded(
                child: deals.isEmpty
                    ? Center(
                        child: _loading
                            ? const CircularProgressIndicator()
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 40,
                                    color: c.onSurfaceVariant.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Nenhuma outra oferta encontrada com este nome.',
                                    style: TextStyle(color: c.onSurfaceVariant),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tente simplificar o nome na busca acima.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.onSurfaceVariant.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      )
                    : ListView.separated(
                        itemCount: deals.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final deal = deals[index];
                          final isBest = lowestPrice != null &&
                              (deal.currentPrice - lowestPrice).abs() < 0.01;

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isBest
                                  ? const Color(0xFF34D399).withValues(
                                      alpha: 0.08,
                                    )
                                  : c.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isBest
                                    ? const Color(0xFF34D399).withValues(
                                        alpha: 0.4,
                                      )
                                    : c.outlineVariant.withValues(alpha: 0.35),
                                width: isBest ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                // Store Platform Badge
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    deal.platform.label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),

                                // Title & discount
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              deal.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                color: c.onSurface,
                                              ),
                                            ),
                                          ),
                                          if (isBest) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF34D399),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: const Text(
                                                'MELHOR PREÇO',
                                                style: TextStyle(
                                                  color: Colors.black,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 9.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          if (deal.discount > 0) ...[
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 5,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF34D399)
                                                    .withValues(alpha: 0.2),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                '-${deal.discount}%',
                                                style: const TextStyle(
                                                  color: Color(0xFF34D399),
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          if (deal.originalPrice > 0 &&
                                              deal.discount > 0) ...[
                                            Text(
                                              deal.formattedOriginalPrice,
                                              style: TextStyle(
                                                decoration:
                                                    TextDecoration.lineThrough,
                                                fontSize: 11,
                                                color: c.onSurfaceVariant,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          Text(
                                            deal.isFree
                                                ? 'GRÁTIS'
                                                : deal.formattedPrice,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13.5,
                                              color: isBest
                                                  ? const Color(0xFF34D399)
                                                  : c.onSurface,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),

                                // Open in store button
                                FilledButton.tonal(
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: () => openStore(context, deal),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Ver',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(width: 3),
                                      Icon(
                                        Icons.open_in_new_rounded,
                                        size: 13,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
