import 'package:flutter/material.dart';

import '../../models/library_game.dart';
import '../../services/library_cover_service.dart';

class LibraryCoverPickerResult {
  const LibraryCoverPickerResult({this.candidate, this.cleared = false});
  final CoverCandidate? candidate;
  final bool cleared;
}

class LibraryCoverPickerDialog extends StatefulWidget {
  const LibraryCoverPickerDialog({
    super.key,
    required this.game,
    this.hasCustomCover = false,
  });

  final LibraryGame game;
  final bool hasCustomCover;

  static Future<LibraryCoverPickerResult?> show(
    BuildContext context,
    LibraryGame game, {
    bool hasCustomCover = false,
  }) => showDialog<LibraryCoverPickerResult>(
    context: context,
    builder: (_) =>
        LibraryCoverPickerDialog(game: game, hasCustomCover: hasCustomCover),
  );

  @override
  State<LibraryCoverPickerDialog> createState() =>
      _LibraryCoverPickerDialogState();
}

class _LibraryCoverPickerDialogState extends State<LibraryCoverPickerDialog> {
  late final TextEditingController _query = TextEditingController(
    text: LibraryCoverService.cleanTitleForSearch(widget.game.title),
  );
  List<CoverCandidate> _results = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _search();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final text = _query.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await LibraryCoverService.instance.searchCovers(text);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Não foi possível buscar capas agora. Verifique sua conexão.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Escolher capa do jogo'),
          const SizedBox(height: 2),
          Text(
            widget.game.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      content: SizedBox(
        width: 580,
        height: 460,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _query,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: const InputDecoration(
                      hintText: 'Digite o nome do jogo…',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _loading ? null : _search,
                  child: const Text('Buscar'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 32,
                            color: c.error,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  : _results.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhuma capa encontrada. Tente simplificar o nome do jogo.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    )
                  : GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 150,
                            childAspectRatio: 0.62,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                          ),
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final item = _results[index];
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.of(
                              context,
                            ).pop(LibraryCoverPickerResult(candidate: item)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: ColoredBox(
                                    color: c.surfaceContainerHigh,
                                    child: Image.network(
                                      item.previewUrl,
                                      fit: BoxFit.cover,
                                      cacheWidth: 300,
                                      errorBuilder: (_, _, _) =>
                                          item.fallbackUrl != null
                                          ? Image.network(
                                              item.fallbackUrl!,
                                              fit: BoxFit.cover,
                                              cacheWidth: 300,
                                              errorBuilder: (_, _, _) =>
                                                  const Center(
                                                    child: Icon(
                                                      Icons
                                                          .broken_image_outlined,
                                                    ),
                                                  ),
                                            )
                                          : const Center(
                                              child: Icon(
                                                Icons.broken_image_outlined,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.source,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: c.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.hasCustomCover)
          TextButton(
            onPressed: () => Navigator.of(
              context,
            ).pop(const LibraryCoverPickerResult(cleared: true)),
            child: const Text('Remover capa'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
