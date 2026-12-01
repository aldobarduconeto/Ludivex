import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/wishlist_item.dart';

class PriceHistoryDialog extends StatelessWidget {
  const PriceHistoryDialog({
    super.key,
    required this.title,
    required this.currentPrice,
    required this.currency,
    this.lowestPrice,
    this.originalPrice,
    this.history = const [],
  });

  final String title;
  final double currentPrice;
  final String currency;
  final double? lowestPrice;
  final double? originalPrice;
  final List<PricePoint> history;

  static void show(
    BuildContext context, {
    required String title,
    required double currentPrice,
    required String currency,
    double? lowestPrice,
    double? originalPrice,
    List<PricePoint> history = const [],
  }) {
    showDialog<void>(
      context: context,
      builder: (_) => PriceHistoryDialog(
        title: title,
        currentPrice: currentPrice,
        currency: currency,
        lowestPrice: lowestPrice,
        originalPrice: originalPrice,
        history: history,
      ),
    );
  }

  String _format(double value) {
    if (value == 0) return 'GRÁTIS';
    final fmt = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: currency == 'BRL' ? r'R$' : currency,
    );
    return fmt.format(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final isLowest = lowestPrice != null && currentPrice <= lowestPrice!;
    final points = List<PricePoint>.from(history)
      ..sort((a, b) => b.date.compareTo(a.date));

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.history_rounded,
                              size: 18,
                              color: c.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Histórico de Preços',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: c.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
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
              const SizedBox(height: 16),

              // Highlight summary cards
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: c.outlineVariant.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Preço Atual',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: c.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _format(currentPrice),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isLowest
                                  ? const Color(0xFF34D399)
                                  : c.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isLowest
                            ? const Color(0xFF34D399).withValues(alpha: 0.12)
                            : c.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isLowest
                              ? const Color(0xFF34D399).withValues(alpha: 0.4)
                              : c.outlineVariant.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Menor Registrado',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: isLowest
                                      ? const Color(0xFF34D399)
                                      : c.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (isLowest) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: Color(0xFF34D399),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _format(lowestPrice ?? currentPrice),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF34D399),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (isLowest) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF34D399).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF34D399).withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: Color(0xFF34D399),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Mínima histórica! O jogo está no menor preço já monitorado.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF34D399),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),

              Text(
                'Registros de Preço',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),

              // History timeline list
              Expanded(
                child: points.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            'O Ludivex está monitorando este jogo. Novos registros serão exibidos conforme as verificações de preço ocorrerem.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: points.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final point = points[index];
                          final isBest = lowestPrice != null &&
                              (point.price - lowestPrice!).abs() < 0.01;
                          final dateStr =
                              DateFormat('dd/MM/yyyy HH:mm').format(
                            point.date.toLocal(),
                          );

                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isBest
                                    ? const Color(0xFF34D399).withValues(
                                        alpha: 0.3,
                                      )
                                    : c.outlineVariant.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                if (point.discount > 0) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF34D399,
                                      ).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '-${point.discount}%',
                                      style: const TextStyle(
                                        color: Color(0xFF34D399),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        dateStr,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: c.onSurfaceVariant,
                                        ),
                                      ),
                                      if (point.store != null)
                                        Text(
                                          point.store!,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: c.onSurfaceVariant
                                                .withValues(alpha: 0.8),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _format(point.price),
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
