import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/library_game.dart';
import '../services/account_library.dart';
import '../services/desktop_store.dart';
import '../services/game_scan_result.dart';
import '../services/game_scanner.dart';
import '../services/library_cover_service.dart';
import '../services/library_service.dart';
import '../services/local_game_launcher.dart';
import '../services/mobile_game_launcher.dart';
import 'store_screen.dart';
import 'widgets/game_roulette_dialog.dart';
import 'widgets/library_cover_dialog.dart';
import 'widgets/library_game_card.dart';
import 'widgets/page_components.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.service,
    this.scanner,
    this.active = true,
  });
  final LibraryService service;
  final bool active;
  final Future<GameScanResult> Function({String? steamFolder})? scanner;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

enum _LibraryFilter {
  all,
  favorites,
  playing,
  backlog,
  completed,
  recent,
  installed,
  available,
}

enum _LibrarySort {
  title('Nome (A–Z)', 'A–Z'),
  reverseTitle('Nome (Z–A)', 'Z–A'),
  store('Loja', 'Loja'),
  recent('Última inicialização', 'Recentes'),
  playtime('Mais jogados', 'Horas');

  const _LibrarySort(this.label, this.shortLabel);
  final String label;
  final String shortLabel;
}

class _LibraryScreenState extends State<LibraryScreen>
    with WidgetsBindingObserver {
  String _query = '';
  String? _source;
  _LibraryFilter _filter = _LibraryFilter.all;
  _LibrarySort? _sort;
  bool _listView = false;
  bool _denseGrid = false;
  final _accounts = AccountLibrary.instance;
  final _covers = LibraryCoverService.instance;
  bool _requestedAccounts = false;
  String? _lastCoverSyncKey;
  final _launching = <String>{};
  final _scanFolder = TextEditingController();
  final _searchController = TextEditingController();
  bool _scanning = false;
  bool _includeAndroidApps = false;
  GameScanResult? _mobileScan;
  String? _mobileScanError;
  bool _askingToScan = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && MobileGameLauncher.supported) _scan(automatic: true);
      if (mounted) _loadAccountsOnEntry();
    });
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadAccountsOnEntry();
      });
    }
  }

  void _loadAccountsOnEntry() {
    if (widget.active && supportsStoreAccounts && !_requestedAccounts) {
      _requestedAccounts = true;
      _refreshAccounts(automatic: true);
    }
  }

  Future<void> _refreshAccounts({bool automatic = false}) async {
    try {
      final failures = await _accounts.refresh();
      if (automatic || !mounted) return;
      _message(
        failures.isEmpty
            ? 'Bibliotecas das lojas atualizadas.'
            : 'Sem atualização para ${failures.map((store) => store.label).join(', ')}. Confira as conexões em Lojas e compatibilidade.',
      );
    } catch (_) {
      if (!automatic) _message('Não foi possível atualizar as lojas.');
    }
  }

  void _scheduleAutoCoverFetch(List<LibraryGame> all) {
    if (!widget.active || all.isEmpty) return;
    final key = all.map((g) => '${g.title}|${g.target}').join('\n');
    if (_lastCoverSyncKey == key) return;
    _lastCoverSyncKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _covers.fetching) return;
      unawaited(
        _covers.fetchMissingCovers(all).catchError((Object _) => 0),
      );
    });
  }

  Future<void> _refreshCovers(
    List<LibraryGame> all, {
    bool force = true,
  }) async {
    if (all.isEmpty) {
      _message('Adicione jogos à biblioteca para buscar capas.');
      return;
    }
    try {
      final found = await _covers.fetchMissingCovers(all, force: force);
      if (!mounted) return;
      _message(
        found > 0
            ? '$found ${found == 1 ? 'capa atualizada' : 'capas atualizadas'}.'
            : 'Nenhuma capa nova encontrada.',
      );
    } catch (_) {
      if (!mounted) return;
      _message('Não foi possível atualizar as capas agora.');
    }
  }

  Future<void> _pickCover(LibraryGame game, {required bool saved}) async {
    final result = await LibraryCoverPickerDialog.show(
      context,
      game,
      hasCustomCover: _covers.coverFor(game) != null,
    );
    if (!mounted || result == null) return;
    try {
      if (result.cleared) {
        await _covers.setManualCover(game.title, null);
        if (saved) await widget.service.setCover(game.id, null);
        _message('Capa removida para ${game.title}.');
      } else if (result.candidate != null) {
        final chosen = result.candidate!;
        final resolvedUrl = await _covers.resolveSelectedUrl(chosen);
        await _covers.setManualCover(
          game.title,
          resolvedUrl,
          source: chosen.source,
        );
        if (saved) await widget.service.setCover(game.id, resolvedUrl);
        _message('Capa de ${game.title} atualizada.');
      }
    } catch (_) {
      _message('Não foi possível salvar a capa selecionada.');
    }
  }

  Future<void> _openStore(StoreProvider provider) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              StoreScreen(library: widget.service, initialProvider: provider),
        ),
      );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && MobileGameLauncher.supported) {
      _scan(automatic: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scanFolder.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _scan({bool automatic = false}) async {
    if (!mounted || _scanning || _askingToScan) return;
    if (!automatic) {
      _askingToScan = true;
      var includeOtherApps = _includeAndroidApps;
      try {
        final allowed = await showDialog<bool>(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, updateDialog) => AlertDialog(
              title: Text(
                MobileGameLauncher.supported
                    ? 'Buscar jogos no celular'
                    : 'Permitir busca de jogos?',
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MobileGameLauncher.supported
                            ? 'O ludivex vai consultar os aplicativos que podem ser abertos neste celular e identificar os classificados como jogos pelo Android. Você escolhe quais adicionar ao seu launcher.'
                            : 'O ludivex vai consultar os registros da Steam e da Epic Games. No Windows, também vai ler os atalhos da área de trabalho e do menu Iniciar para encontrar jogos da EA e Ubisoft, além dos jogos da Xbox Store registrados no sistema. Bibliotecas adicionais da Steam também serão consultadas.',
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'A busca fica neste dispositivo. Ao terminar, você escolhe adicionar todos os jogos encontrados ou somente alguns.',
                      ),
                      const SizedBox(height: 16),
                      if (MobileGameLauncher.supported)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Incluir aplicativos sem categoria de jogo',
                          ),
                          subtitle: const Text(
                            'Use se algum jogo não aparecer na busca padrão.',
                          ),
                          value: includeOtherApps,
                          onChanged: (value) => updateDialog(
                            () => includeOtherApps = value ?? false,
                          ),
                        )
                      else
                        TextField(
                          controller: _scanFolder,
                          decoration: const InputDecoration(
                            labelText:
                                'Pasta da Steam ou SteamLibrary (opcional)',
                            helperText:
                                'Informe se a instalação estiver em outro local.',
                            helperMaxLines: 2,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Agora não'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(
                    MobileGameLauncher.supported
                        ? 'Buscar jogos'
                        : 'Permitir e buscar',
                  ),
                ),
              ],
            ),
          ),
        );
        if (allowed != true || !mounted) return;
        _includeAndroidApps = includeOtherApps;
      } finally {
        _askingToScan = false;
      }
    }
    setState(() {
      _scanning = true;
      _mobileScanError = null;
    });
    try {
      final scanner =
          widget.scanner ??
          (MobileGameLauncher.supported
              ? ({String? steamFolder}) => MobileGameLauncher.scan(
                  includeOtherApps: _includeAndroidApps,
                )
              : scanInstalledGames);
      final result = await scanner(steamFolder: _scanFolder.text);
      if (!mounted) return;
      setState(() {
        _scanning = false;
        if (MobileGameLauncher.supported) _mobileScan = result;
      });
      if (!automatic) await _reviewScan(result);
    } catch (_) {
      if (!mounted) return;
      if (automatic) {
        setState(
          () => _mobileScanError =
              'Não foi possível buscar os jogos do celular. Tente novamente.',
        );
      } else {
        _message(
          'Não foi possível concluir a busca. Verifique o acesso ao dispositivo e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  List<LibraryGame> _newGames(GameScanResult result) {
    final ids = widget.service.items.map((g) => g.id).toSet();
    final targets = widget.service.items.map((g) => g.target).toSet();
    return result.games
        .where((g) => !ids.contains(g.id) && !targets.contains(g.target))
        .toList();
  }

  Future<void> _reviewScan(GameScanResult result) {
    final fresh = _newGames(result);
    return showDialog<void>(
      context: context,
      builder: (_) => _ScanResultsDialog(
        service: widget.service,
        games: fresh,
        warnings: result.warnings,
        alreadyAdded: result.games.length - fresh.length,
        mobile: MobileGameLauncher.supported,
      ),
    );
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _launch(LibraryGame game, {bool fromAccount = false}) async {
    if (_launching.contains(game.id)) return;
    setState(() => _launching.add(game.id));
    try {
      if (fromAccount) await widget.service.importGames([game]);
      final recorded = await widget.service.launch(game);
      _message(
        recorded
            ? 'Inicialização solicitada para ${game.title}.'
            : 'Inicialização solicitada. Não foi possível atualizar o histórico.',
      );
    } catch (_) {
      _message(
        'Não foi possível iniciar ${game.title}. Confira o destino e se o jogo e o launcher estão instalados neste dispositivo.',
      );
    } finally {
      if (mounted) setState(() => _launching.remove(game.id));
    }
  }

  Future<void> _toggleFavorite(LibraryGame game) async {
    try {
      if (!widget.service.items.any((item) => item.id == game.id)) {
        await widget.service.importGames([game]);
      }
      await widget.service.setFavorite(game.id, !game.favorite);
    } catch (_) {
      _message('Não foi possível atualizar os favoritos.');
    }
  }

  String? _unavailableLabel(LibraryGame game) {
    if (LibraryGame.storeTarget(game.target) != null &&
        !supportsStoreAccounts) {
      return 'Disponível no computador';
    }
    if (LibraryGame.androidPackage(game.target) != null &&
        !MobileGameLauncher.supported) {
      return 'Disponível no Android';
    }
    if ((game.local && !supportsLocalGames) ||
        (LibraryGame.isWindowsAppTarget(game.target) && !supportsWindowsApps)) {
      return 'Disponível no computador';
    }
    return null;
  }

  ({LibraryGame game, String badge})? _pickSpotlight(
    List<LibraryGame> all,
    Map<String, AccountGame> accounts,
  ) {
    if (all.isEmpty) return null;
    final eligible = all
        .where(
          (g) =>
              !LibraryCoverService.isLikelyNonGameTool(g.title) &&
              _unavailableLabel(g) == null,
        )
        .toList();
    if (eligible.isEmpty) return null;

    final recent = eligible.where((g) => g.lastLaunchedAt != null).toList()
      ..sort((a, b) => b.lastLaunchedAt!.compareTo(a.lastLaunchedAt!));
    if (recent.isNotEmpty) {
      return (game: recent.first, badge: 'CONTINUAR JOGANDO');
    }

    final favs = eligible.where((g) => g.favorite).toList();
    if (favs.isNotEmpty) {
      final withCover = favs.where((g) => _covers.coverFor(g) != null);
      return (
        game: withCover.isNotEmpty ? withCover.first : favs.first,
        badge: 'FAVORITO',
      );
    }

    final withCover = eligible
        .where(
          (g) =>
              _covers.coverFor(g) != null &&
              accounts[g.target]?.game.installed != false,
        )
        .toList();
    if (withCover.isNotEmpty) {
      return (game: withCover.first, badge: 'EM DESTAQUE');
    }
    return (game: eligible.first, badge: 'EM DESTAQUE');
  }

  Widget _buildSpotlightHero(
    BuildContext context, {
    required LibraryGame game,
    required String badge,
    required AccountGame? account,
    required bool isSaved,
  }) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final coverUrl = _covers.coverFor(game);
    final install = account?.game.installed == false;
    final busy = _launching.contains(game.id);
    final unavailable = _unavailableLabel(game);
    final style = LibraryPlatformStyle.resolve(
      game.source,
      c,
      local: game.local,
      android: LibraryGame.androidPackage(game.target) != null,
    );
    final last = game.lastLaunchedAt?.toLocal();
    final localization = MaterialLocalizations.of(context);
    final metaLine = last != null
        ? 'Última sessão: ${localization.formatShortDate(last)} às ${localization.formatTimeOfDay(TimeOfDay.fromDateTime(last))}'
        : install
        ? 'Disponível na conta ${game.source} para instalar'
        : game.local
        ? 'Instalado neste dispositivo'
        : 'Pronto para iniciar via ${game.source}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF13151D),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Stack(
            children: [
              // Ambient blurred cover backdrop
              Positioned.fill(
                child: coverUrl != null
                    ? ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                        child: Transform.scale(
                          scale: 1.15,
                          child: Image.network(
                            coverUrl,
                            fit: BoxFit.cover,
                            cacheWidth: 320,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      )
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              style.tint.withValues(alpha: 0.28),
                              const Color(0xFF13151D),
                            ],
                          ),
                        ),
                      ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      stops: const [0.0, 0.55, 1.0],
                      colors: [
                        const Color(0xEE0D0F16),
                        const Color(0xC80E1018),
                        const Color(0xEE0D0F16),
                      ],
                    ),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 640;
                  final actionButtons = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: busy || unavailable != null
                            ? null
                            : () => install
                                  ? _openStore(account!.store)
                                  : _launch(game, fromAccount: !isSaved),
                        icon: Icon(
                          busy
                              ? Icons.hourglass_top
                              : install
                              ? Icons.download_rounded
                              : Icons.play_arrow_rounded,
                          size: 18,
                        ),
                        label: Text(
                          busy
                              ? 'Iniciando…'
                              : install
                              ? 'Instalar'
                              : 'Jogar agora',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () =>
                            _details(game, account: account, saved: isSaved),
                        child: const Text('Detalhes', style: TextStyle(fontSize: 13)),
                      ),
                    ],
                  );

                  return Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 12 : 14,
                      vertical: compact ? 10 : 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            // Crisp poster preview
                            Container(
                              width: compact ? 54 : 64,
                              height: compact ? 74 : 88,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: coverUrl != null
                                    ? Image.network(
                                        coverUrl,
                                        fit: BoxFit.cover,
                                        cacheWidth: 260,
                                        errorBuilder: (_, _, _) => Container(
                                          color: style.tint.withValues(
                                            alpha: 0.22,
                                          ),
                                          child: Icon(
                                            style.icon,
                                            color: style.tint,
                                            size: 24,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        color: style.tint.withValues(
                                          alpha: 0.20,
                                        ),
                                        child: Icon(
                                          style.icon,
                                          color: style.tint,
                                          size: 24,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: c.primary.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(5),
                                          border: Border.all(
                                            color: c.primary.withValues(alpha: 0.45),
                                          ),
                                        ),
                                        child: Text(
                                          badge,
                                          style: TextStyle(
                                            color: Color.lerp(
                                              c.primary,
                                              Colors.white,
                                              theme.brightness ==
                                                      Brightness.dark
                                                  ? 0.15
                                                  : 0.65,
                                            ),
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.6,
                                          ),
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              color: style.tint,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            game.source,
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    game.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    metaLine,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!compact) ...[
                              const SizedBox(width: 14),
                              actionButtons,
                            ],
                          ],
                        ),
                        if (compact) ...[
                          const SizedBox(height: 10),
                          actionButtons,
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _details(
    LibraryGame game, {
    AccountGame? account,
    bool saved = true,
  }) => showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final c = theme.colorScheme;
      final lastLaunch = game.lastLaunchedAt?.toLocal();
      final localization = MaterialLocalizations.of(dialogContext);
      final unavailable = _unavailableLabel(game);
      final coverUrl = _covers.coverFor(game);
      final install = account != null && !account.game.installed;
      final style = LibraryPlatformStyle.resolve(
        game.source,
        c,
        local: game.local,
        android: LibraryGame.androidPackage(game.target) != null,
      );

      return Dialog(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: c.outlineVariant.withValues(alpha: 0.45)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cinematic blurred cover header
                SizedBox(
                  height: 164,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (coverUrl != null)
                        ImageFiltered(
                          imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                          child: Transform.scale(
                            scale: 1.15,
                            child: Image.network(
                              coverUrl,
                              fit: BoxFit.cover,
                              cacheWidth: 320,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                          ),
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                style.tint.withValues(alpha: 0.3),
                                c.surfaceContainerLow,
                              ],
                            ),
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.55, 1.0],
                            colors: [
                              c.surfaceContainerLow.withValues(alpha: 0.25),
                              c.surfaceContainerLow.withValues(alpha: 0.88),
                              c.surfaceContainerLow,
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: IconButton.filledTonal(
                          tooltip: 'Fechar',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.45,
                            ),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ),
                      Positioned(
                        left: 22,
                        right: 56,
                        bottom: 14,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              width: 86,
                              height: 116,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: coverUrl != null
                                    ? Image.network(
                                        coverUrl,
                                        fit: BoxFit.cover,
                                        cacheWidth: 300,
                                        errorBuilder: (_, _, _) => Container(
                                          color: style.tint.withValues(
                                            alpha: 0.2,
                                          ),
                                          child: Icon(
                                            style.icon,
                                            color: style.tint,
                                            size: 30,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        color: style.tint.withValues(
                                          alpha: 0.18,
                                        ),
                                        child: Icon(
                                          style.icon,
                                          color: style.tint,
                                          size: 30,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: style.tint.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          style.icon,
                                          size: 13,
                                          color: style.tint,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          game.source,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: style.tint,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    game.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Metadata grid
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: c.outlineVariant.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Status',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: c.onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        unavailable ??
                                            (account != null
                                                ? (account.game.installed
                                                      ? 'Instalado'
                                                      : 'Disponível para instalar')
                                                : game.local
                                                ? 'Executável local'
                                                : 'Pronto via plataforma'),
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Última sessão',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: c.onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        lastLaunch == null
                                            ? 'Nunca iniciado'
                                            : '${localization.formatShortDate(lastLaunch)} · '
                                                  '${localization.formatTimeOfDay(TimeOfDay.fromDateTime(lastLaunch))}',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Tempo de jogo',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: c.onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.timer_outlined,
                                            size: 15,
                                            color: c.primary,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            game.formattedPlaytime,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Status no Backlog',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: c.onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        game.backlogLabel ?? 'Não definido',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: game.backlogStatus == 'playing'
                                                  ? Colors.greenAccent
                                                  : (game.backlogStatus == 'completed'
                                                      ? Colors.amberAccent
                                                      : c.onSurface),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (game.launchArguments != null &&
                                game.launchArguments!.isNotEmpty) ...[
                              const Divider(height: 18),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Argumentos de inicialização',
                                    style: theme.textTheme.labelSmall
                                        ?.copyWith(
                                          color: c.onSurfaceVariant,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  SelectableText(
                                    game.launchArguments!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFamily: 'monospace',
                                      color: c.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const Divider(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Destino de inicialização',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: c.onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      SelectableText(
                                        game.target,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Copiar destino',
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                  ),
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: game.target),
                                    );
                                    _message('Destino copiado.');
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(dialogContext);
                              _pickCover(game, saved: saved);
                            },
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 16,
                            ),
                            label: Text(
                              coverUrl == null ? 'Buscar capa' : 'Trocar capa',
                            ),
                          ),
                          if (saved)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 40),
                              ),
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                _edit(game);
                              },
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Editar'),
                            ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                            ),
                            onPressed:
                                unavailable != null ||
                                    _launching.contains(game.id)
                                ? null
                                : () {
                                    Navigator.pop(dialogContext);
                                    if (install) {
                                      _openStore(account.store);
                                    } else {
                                      _launch(game, fromAccount: !saved);
                                    }
                                  },
                            icon: Icon(
                              install
                                  ? Icons.download_rounded
                                  : Icons.play_arrow_rounded,
                              size: 19,
                            ),
                            label: Text(install ? 'Ver instalação' : 'Jogar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Future<void> _edit([LibraryGame? game]) => showDialog<void>(
    context: context,
    builder: (_) => _LibraryGameDialog(service: widget.service, game: game),
  );

  Future<void> _remove(LibraryGame game) async {
    try {
      await widget.service.remove(game.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${game.title} removido da biblioteca.'),
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () async {
              try {
                await widget.service.save(game);
              } catch (_) {
                _message('Não foi possível restaurar o jogo.');
              }
            },
          ),
        ),
      );
    } catch (_) {
      _message('Não foi possível remover o jogo.');
    }
  }

  Widget _buildFilterPill({
    required ColorScheme c,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
    Color? dotColor,
    String? count,
  }) {
    return Material(
      color: selected ? c.primaryContainer : c.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? c.primary.withValues(alpha: 0.45)
                  : c.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ] else if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? c.onPrimaryContainer : c.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? c.onPrimaryContainer : c.onSurface,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 5),
                Text(
                  count,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? c.onPrimaryContainer.withValues(alpha: 0.78)
                        : c.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewToggle(ColorScheme c) => Container(
    height: 40,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: c.surface,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: c.outlineVariant.withValues(alpha: 0.4)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (isList, icon, tooltip) in const [
          (false, Icons.grid_view_rounded, 'Grade de capas'),
          (true, Icons.view_list_rounded, 'Lista detalhada'),
        ])
          Tooltip(
            message: tooltip,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _listView = isList),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 34,
                height: 32,
                decoration: BoxDecoration(
                  color: _listView == isList
                      ? c.primaryContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color: _listView == isList
                      ? c.onPrimaryContainer
                      : c.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([widget.service, _accounts, _covers]),
    builder: (context, _) {
      final theme = Theme.of(context);
      final c = theme.colorScheme;
      final accounts = {
        if (supportsStoreAccounts)
          for (final entry in _accounts.games)
            entry.store.target(entry.game.id): entry,
      };
      final saved = {
        for (final game in widget.service.items) game.target: game,
      };
      final playable = widget.service.items
          .where(
            (game) =>
                accounts[game.target]?.game.installed != false &&
                _unavailableLabel(game) == null,
          )
          .toList();
      final all = [
        ...widget.service.items,
        for (final entry in accounts.entries)
          if (!saved.containsKey(entry.key))
            LibraryGame(
              id: entry.key,
              title: entry.value.game.title,
              source: entry.value.store.label,
              target: entry.key,
            ),
      ];
      _scheduleAutoCoverFetch(all);

      final mobileGames = _mobileScan == null
          ? const <LibraryGame>[]
          : _newGames(_mobileScan!);
      final sourceCounts = <String, int>{};
      for (final g in all) {
        sourceCounts[g.source] = (sourceCounts[g.source] ?? 0) + 1;
      }
      final sources = sourceCounts.keys.toList()..sort();
      final active = sources.contains(_source) ? _source : null;
      final games = all
          .where(
            (g) =>
                (active == null || g.source == active) &&
                g.title.toLowerCase().contains(_query) &&
                switch (_filter) {
                  _LibraryFilter.all => true,
                  _LibraryFilter.favorites => g.favorite,
                  _LibraryFilter.playing => g.backlogStatus == 'playing',
                  _LibraryFilter.backlog => g.backlogStatus == 'backlog',
                  _LibraryFilter.completed => g.backlogStatus == 'completed',
                  _LibraryFilter.recent => g.lastLaunchedAt != null,
                  _LibraryFilter.installed =>
                    accounts[g.target]?.game.installed ?? false,
                  _LibraryFilter.available =>
                    accounts[g.target]?.game.installed == false,
                },
          )
          .toList();
      final sort =
          _sort ??
          (_filter == _LibraryFilter.recent
              ? _LibrarySort.recent
              : _LibrarySort.title);
      games.sort((a, b) {
        final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        final byStore = a.source.toLowerCase().compareTo(
          b.source.toLowerCase(),
        );
        final byRecent = (b.lastLaunchedAt?.millisecondsSinceEpoch ?? 0)
            .compareTo(a.lastLaunchedAt?.millisecondsSinceEpoch ?? 0);
        final byPlaytime = b.playtimeMinutes.compareTo(a.playtimeMinutes);
        return switch (sort) {
          _LibrarySort.title => byTitle,
          _LibrarySort.reverseTitle => -byTitle,
          _LibrarySort.store => byStore == 0 ? byTitle : byStore,
          _LibrarySort.recent => byRecent == 0 ? byTitle : byRecent,
          _LibrarySort.playtime => byPlaytime == 0 ? byTitle : byPlaytime,
        };
      });

      final hasActiveFilters =
          _query.isNotEmpty || active != null || _filter != _LibraryFilter.all;
      final spotlight = !hasActiveFilters
          ? _pickSpotlight(all, accounts)
          : null;
      final gutter = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 28.0;

      Widget gameTile(BuildContext context, int index) {
        final game = games[index];
        final account = accounts[game.target];
        final isSaved = saved.containsKey(game.target);
        final install = account?.game.installed == false;
        return LibraryGameCard(
          key: ValueKey(game.id),
          game: game,
          compact: _listView,
          busy: _launching.contains(game.id),
          coverUrl: _covers.coverFor(game),
          loadingCover: _covers.isLoadingCover(game),
          unavailableLabel: _unavailableLabel(game),
          installAction: install,
          onPlay: () => install
              ? _openStore(account!.store)
              : _launch(game, fromAccount: !isSaved),
          onDetails: () => _details(game, account: account, saved: isSaved),
          onFavorite: () => _toggleFavorite(game),
          onPickCover: () => _pickCover(game, saved: isSaved),
          onEdit: isSaved ? () => _edit(game) : null,
          onRemove: isSaved ? () => _remove(game) : null,
        );
      }

      return CustomScrollView(
        key: const PageStorageKey('library'),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 14, gutter, 10),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.service.activeSessionGameId != null) ...[
                    Builder(
                      builder: (context) {
                        final active = all
                            .where(
                              (g) => g.id == widget.service.activeSessionGameId,
                            )
                            .firstOrNull;
                        if (active == null) return const SizedBox.shrink();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.greenAccent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Colors.greenAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      const TextSpan(
                                        text: 'SESSÃO ATIVA: ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 12,
                                          color: Colors.greenAccent,
                                        ),
                                      ),
                                      TextSpan(
                                        text: active.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 10),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                ),
                                onPressed: () async {
                                  await widget.service.endActiveSession();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Sessão finalizada e tempo de jogo registrado!',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.stop_circle_outlined,
                                  size: 16,
                                ),
                                label: const Text('Encerrar sessão'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  // Modern slim header bar
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 680;
                      final titleRow = Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            'Biblioteca',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              fontSize: 22,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              '${all.length}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: c.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      );

                      final actions = Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            onPressed: () => _edit(),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Adicionar', style: TextStyle(fontSize: 12.5)),
                          ),
                          if (supportsGameScan || MobileGameLauncher.supported)
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              onPressed: _scanning ? null : _scan,
                              icon: _scanning
                                  ? const SizedBox(
                                      width: 13,
                                      height: 13,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.travel_explore_rounded,
                                      size: 15,
                                    ),
                              label: Text(
                                _scanning
                                    ? 'Buscando…'
                                    : MobileGameLauncher.supported
                                    ? 'Celular'
                                    : 'Importar',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            onPressed: _covers.fetching
                                ? null
                                : () => _refreshCovers(all, force: true),
                            icon: _covers.fetching
                                ? const SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.photo_library_outlined,
                                    size: 15,
                                  ),
                            label: Text(
                              _covers.fetching
                                  ? '${_covers.completedCount}/${_covers.totalCount}'
                                  : 'Capas',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Tooltip(
                            message: 'Sortear jogo',
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(34, 34),
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                ),
                                onPressed: playable.isEmpty
                                    ? null
                                    : () => GameRouletteDialog.show(
                                        context,
                                        playable,
                                      ),
                                child: const Icon(
                                  Icons.casino_outlined,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Mais opções',
                            onSelected: (action) async {
                              switch (action) {
                                case 'refresh_accounts':
                                  await _refreshAccounts();
                                case 'stores':
                                  if (!context.mounted) return;
                                  await Navigator.of(context).push<void>(
                                    MaterialPageRoute(
                                      builder: (_) => StoreScreen(
                                        library: widget.service,
                                      ),
                                    ),
                                  );
                                case 'clear_covers':
                                  await _covers.clearCache();
                                  _lastCoverSyncKey = null;
                                  _message('Cache de capas limpo.');
                              }
                            },
                            itemBuilder: (_) => [
                              if (supportsStoreAccounts) ...[
                                PopupMenuItem(
                                  value: 'refresh_accounts',
                                  enabled: !_accounts.loading,
                                  child: ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.sync_rounded,
                                      size: 18,
                                    ),
                                    title: Text(
                                      _accounts.loading
                                          ? 'Atualizando lojas…'
                                          : 'Atualizar jogos das contas',
                                    ),
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'stores',
                                  child: ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      Icons.storefront_outlined,
                                      size: 18,
                                    ),
                                    title: Text('Lojas e compatibilidade'),
                                  ),
                                ),
                                const PopupMenuDivider(),
                              ],
                              const PopupMenuItem(
                                value: 'clear_covers',
                                child: ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(
                                    Icons.cleaning_services_outlined,
                                    size: 18,
                                  ),
                                  title: Text('Limpar cache de capas'),
                                ),
                              ),
                            ],
                            child: Container(
                              height: 34,
                              width: 34,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: c.outlineVariant.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                              child: Icon(
                                Icons.more_horiz_rounded,
                                size: 17,
                                color: c.onSurface,
                              ),
                            ),
                          ),
                        ],
                      );

                      if (wide) {
                        return Row(
                          children: [
                            Expanded(child: titleRow),
                            const SizedBox(width: 12),
                            actions,
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [titleRow, const SizedBox(height: 10), actions],
                      );
                    },
                  ),
                  const SizedBox(height: 12),

                  // Spotlight featured hero banner
                  if (spotlight != null)
                    _buildSpotlightHero(
                      context,
                      game: spotlight.game,
                      badge: spotlight.badge,
                      account: accounts[spotlight.game.target],
                      isSaved: saved.containsKey(spotlight.game.target),
                    ),

                  if (MobileGameLauncher.supported &&
                      (_mobileScan != null || _mobileScanError != null)) ...[
                    SectionPanel(
                      title: 'Jogos detectados no celular',
                      icon: Icons.phone_android_rounded,
                      children: [
                        Text(
                          _mobileScanError ??
                              '${mobileGames.length} ${mobileGames.length == 1 ? 'jogo novo encontrado' : 'jogos novos encontrados'}. Escolha quais adicionar à biblioteca.',
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _mobileScanError != null
                              ? OutlinedButton.icon(
                                  onPressed: _scanning
                                      ? null
                                      : () => _scan(automatic: true),
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Tentar novamente'),
                                )
                              : FilledButton.icon(
                                  onPressed: mobileGames.isEmpty
                                      ? null
                                      : () => _reviewScan(_mobileScan!),
                                  icon: const Icon(Icons.playlist_add),
                                  label: const Text(
                                    'Revisar jogos encontrados',
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ],
                  if (defaultTargetPlatform == TargetPlatform.iOS)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: Text(
                        'No iPhone, adicione jogos por um link de abertura compatível fornecido pelo jogo. O iOS não permite listar todos os aplicativos instalados.',
                      ),
                    ),

                  // Floating modern search + sort + density + view bar
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 580;
                      final searchField = SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onChanged: (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
                          style: theme.textTheme.bodyMedium,
                          decoration: InputDecoration(
                            hintText: 'Buscar na biblioteca…',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            fillColor: c.surface,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(11),
                              borderSide: BorderSide(
                                color: c.outlineVariant.withValues(alpha: 0.4),
                              ),
                            ),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 19,
                              color: c.onSurfaceVariant,
                            ),
                            suffixIcon: ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _searchController,
                              builder: (context, value, _) => value.text.isEmpty
                                  ? const SizedBox.shrink()
                                  : IconButton(
                                      tooltip: 'Limpar busca',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 17,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _query = '');
                                      },
                                    ),
                            ),
                          ),
                        ),
                      );

                      final sortMenu = PopupMenuButton<_LibrarySort>(
                        tooltip: 'Ordenar jogos',
                        initialValue: sort,
                        onSelected: (value) => setState(() => _sort = value),
                        itemBuilder: (_) => [
                          for (final option in _LibrarySort.values)
                            PopupMenuItem(
                              value: option,
                              child: Text(option.label),
                            ),
                        ],
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: c.outlineVariant.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.sort_rounded,
                                size: 16,
                                color: c.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                sort.shortLabel,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: c.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      );

                      final densityToggle = !_listView
                          ? Tooltip(
                              message: _denseGrid
                                  ? 'Capas maiores'
                                  : 'Mais capas por linha',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(11),
                                onTap: () =>
                                    setState(() => _denseGrid = !_denseGrid),
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: _denseGrid
                                        ? c.primaryContainer
                                        : c.surface,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: _denseGrid
                                          ? c.primary.withValues(alpha: 0.45)
                                          : c.outlineVariant.withValues(
                                              alpha: 0.4,
                                            ),
                                    ),
                                  ),
                                  child: Icon(
                                    _denseGrid
                                        ? Icons.view_module_rounded
                                        : Icons.grid_on_rounded,
                                    size: 18,
                                    color: _denseGrid
                                        ? c.onPrimaryContainer
                                        : c.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            )
                          : null;

                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            searchField,
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                sortMenu,
                                const Spacer(),
                                if (densityToggle != null) ...[
                                  densityToggle,
                                  const SizedBox(width: 8),
                                ],
                                _buildViewToggle(c),
                              ],
                            ),
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: searchField),
                          const SizedBox(width: 8),
                          sortMenu,
                          if (densityToggle != null) ...[
                            const SizedBox(width: 8),
                            densityToggle,
                          ],
                          const SizedBox(width: 8),
                          _buildViewToggle(c),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),

                  // Sleek single-row horizontally scrollable filter pill strip
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (filter, label, icon) in [
                          (_LibraryFilter.all, 'Todos', Icons.apps_rounded),
                          (
                            _LibraryFilter.favorites,
                            'Favoritos',
                            Icons.star_rounded,
                          ),
                          (
                            _LibraryFilter.playing,
                            'Jogando',
                            Icons.play_circle_filled_rounded,
                          ),
                          (
                            _LibraryFilter.backlog,
                            'Backlog',
                            Icons.bookmark_added_rounded,
                          ),
                          (
                            _LibraryFilter.completed,
                            'Zerados',
                            Icons.emoji_events_rounded,
                          ),
                          (
                            _LibraryFilter.recent,
                            'Recentes',
                            Icons.history_rounded,
                          ),
                          if (supportsStoreAccounts) ...[
                            (
                              _LibraryFilter.installed,
                              'Instalados',
                              Icons.check_circle_outline_rounded,
                            ),
                            (
                              _LibraryFilter.available,
                              'Para instalar',
                              Icons.download_rounded,
                            ),
                          ],
                        ]) ...[
                          _buildFilterPill(
                            c: c,
                            label: label,
                            icon: icon,
                            selected: _filter == filter,
                            onTap: () => setState(() => _filter = filter),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (sources.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Container(
                              width: 1,
                              height: 18,
                              color: c.outlineVariant.withValues(alpha: 0.45),
                            ),
                          ),
                          for (final source in sources) ...[
                            Builder(
                              builder: (context) {
                                final style = LibraryPlatformStyle.resolve(
                                  source,
                                  c,
                                );
                                final count = sourceCounts[source] ?? 0;
                                return _buildFilterPill(
                                  c: c,
                                  label: style.shortLabel,
                                  dotColor: style.tint,
                                  count: '$count',
                                  selected: source == active,
                                  onTap: () => setState(
                                    () => _source = source == active
                                        ? null
                                        : source,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ],
                    ),
                  ),

                  if (hasActiveFilters && all.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          Text(
                            'Exibindo ${games.length} de ${all.length} jogos',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _query = '';
                                _source = null;
                                _filter = _LibraryFilter.all;
                              });
                            },
                            child: const Text('Limpar filtros'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (games.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: AppEmptyState(
                  icon: all.isEmpty
                      ? Icons.sports_esports_outlined
                      : Icons.search_off_rounded,
                  title: all.isEmpty
                      ? 'Sua biblioteca começa com seu primeiro jogo.'
                      : 'Nenhum jogo encontrado.',
                  description: all.isEmpty
                      ? MobileGameLauncher.supported
                            ? 'Encontre os jogos instalados no celular e escolha quais adicionar à sua coleção.'
                            : 'Adicione seus jogos ou busque instalações neste dispositivo para começar.'
                      : 'Experimente outra busca, plataforma ou filtro.',
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 36),
              sliver: _listView
                  ? SliverList.separated(
                      itemCount: games.length,
                      itemBuilder: gameTile,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                    )
                  : SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final gap = _denseGrid ? 12.0 : 16.0;
                        final scale = MediaQuery.textScalerOf(
                          context,
                        ).scale(1).clamp(1.0, 1.8);
                        final baseWidth = _denseGrid
                            ? (constraints.crossAxisExtent < 500 ? 136.0 : 156.0)
                            : (constraints.crossAxisExtent < 500
                                  ? 156.0
                                  : 192.0);
                        final fitted =
                            ((constraints.crossAxisExtent + gap) /
                                    (baseWidth * scale.clamp(1.0, 1.3) + gap))
                                .floor();
                        final columns = fitted.clamp(
                          constraints.crossAxisExtent < 340 ? 1 : 2,
                          _denseGrid ? 9 : 7,
                        );
                        final aspectRatio = (0.71 / scale.clamp(1.0, 1.3))
                            .clamp(0.54, 0.72);
                        return SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                childAspectRatio: aspectRatio,
                                mainAxisSpacing: gap,
                                crossAxisSpacing: gap,
                              ),
                          itemCount: games.length,
                          itemBuilder: gameTile,
                        );
                      },
                    ),
            ),
        ],
      );
    },
  );
}

class _ScanResultsDialog extends StatefulWidget {
  const _ScanResultsDialog({
    required this.service,
    required this.games,
    required this.warnings,
    required this.alreadyAdded,
    this.mobile = false,
  });
  final LibraryService service;
  final List<LibraryGame> games;
  final List<String> warnings;
  final int alreadyAdded;
  final bool mobile;

  @override
  State<_ScanResultsDialog> createState() => _ScanResultsDialogState();
}

class _ScanResultsDialogState extends State<_ScanResultsDialog> {
  final _selected = <String>{};
  bool _saving = false;
  bool _choosing = false;
  String? _error;

  Future<void> _import(List<LibraryGame> games) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.importGames(games);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Não foi possível salvar os jogos. Tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.games.isEmpty
            ? 'Busca concluída'
            : '${widget.games.length} jogos encontrados',
      ),
      content: SizedBox(
        width: 540,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.games.isEmpty
                  ? widget.alreadyAdded > 0
                        ? 'Os jogos encontrados já estão na sua biblioteca.'
                        : widget.mobile
                        ? 'Nenhum jogo foi identificado. Tente buscar novamente incluindo aplicativos sem categoria de jogo.'
                        : 'Nenhum jogo instalado foi encontrado nas pastas consultadas. Você pode informar uma pasta da Steam na próxima busca ou adicionar jogos manualmente.'
                  : 'Quer adicionar todos ou escolher jogos específicos?',
            ),
            if (widget.alreadyAdded > 0)
              Text(
                '${widget.alreadyAdded} jogos já adicionados foram ignorados.',
              ),
            for (final warning in widget.warnings)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(warning),
              ),
            if (widget.games.isNotEmpty) ...[
              const SizedBox(height: 12),
              if (_choosing)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Selecionar todos (${_selected.length}/${widget.games.length})',
                  ),
                  value: _selected.length == widget.games.length,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() {
                          _selected.clear();
                          if (value == true) {
                            _selected.addAll(widget.games.map((g) => g.id));
                          }
                        }),
                ),
              Flexible(
                child: SizedBox(
                  height: 300,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: widget.games.length,
                    itemBuilder: (context, index) {
                      final game = widget.games[index];
                      return _choosing
                          ? CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(game.title),
                              subtitle: Text(game.source),
                              value: _selected.contains(game.id),
                              onChanged: _saving
                                  ? null
                                  : (value) => setState(() {
                                      if (value == true) {
                                        _selected.add(game.id);
                                      } else {
                                        _selected.remove(game.id);
                                      }
                                    }),
                            )
                          : ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.sports_esports_outlined,
                              ),
                              title: Text(game.title),
                              subtitle: Text(game.source),
                            );
                    },
                  ),
                ),
              ),
            ],
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(widget.games.isEmpty ? 'Fechar' : 'Cancelar'),
        ),
        if (widget.games.isNotEmpty && !_choosing) ...[
          OutlinedButton(
            onPressed: _saving ? null : () => setState(() => _choosing = true),
            child: const Text('Escolher jogos'),
          ),
          FilledButton(
            onPressed: _saving ? null : () => _import(widget.games),
            child: Text(_saving ? 'Adicionando…' : 'Adicionar todos'),
          ),
        ],
        if (_choosing)
          FilledButton(
            onPressed: _saving || _selected.isEmpty
                ? null
                : () => _import(
                    widget.games
                        .where((g) => _selected.contains(g.id))
                        .toList(),
                  ),
            child: Text(
              _saving
                  ? 'Adicionando…'
                  : 'Adicionar selecionados (${_selected.length})',
            ),
          ),
      ],
    ),
  );
}

class _LibraryGameDialog extends StatefulWidget {
  const _LibraryGameDialog({required this.service, this.game});
  final LibraryService service;
  final LibraryGame? game;
  @override
  State<_LibraryGameDialog> createState() => _LibraryGameDialogState();
}

class _LibraryGameDialogState extends State<_LibraryGameDialog> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.game?.title);
  late final _source = TextEditingController(
    text:
        widget.game?.source ??
        (MobileGameLauncher.supported
            ? 'Android'
            : defaultTargetPlatform == TargetPlatform.iOS
            ? 'iOS'
            : 'Steam'),
  );
  late final _target = TextEditingController(text: widget.game?.target);
  late final _coverUrl = TextEditingController(text: widget.game?.coverUrl);
  late final _playtimeHours = TextEditingController(
    text: widget.game != null && widget.game!.playtimeMinutes > 0
        ? (widget.game!.playtimeMinutes / 60.0).toStringAsFixed(1).replaceAll('.0', '')
        : '',
  );
  late final _launchArgs = TextEditingController(
    text: widget.game?.launchArguments,
  );
  late String? _backlogStatus = widget.game?.backlogStatus;
  late bool _local = widget.game?.local ?? false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _source.dispose();
    _target.dispose();
    _coverUrl.dispose();
    _playtimeHours.dispose();
    _launchArgs.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final hours =
          double.tryParse(_playtimeHours.text.replaceAll(',', '.')) ?? 0.0;
      final totalMinutes = (hours * 60).round();
      await widget.service.save(
        LibraryGame(
          id:
              widget.game?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          title: _title.text.trim(),
          source: _source.text.trim(),
          target: _target.text.trim(),
          local: _local,
          coverUrl: LibraryGame.sanitizeCoverUrl(_coverUrl.text),
          playtimeMinutes: totalMinutes,
          backlogStatus: _backlogStatus,
          launchArguments: _launchArgs.text.trim().isEmpty
              ? null
              : _launchArgs.text.trim(),
          favorite: widget.game?.favorite ?? false,
          lastLaunchedAt: widget.game?.lastLaunchedAt,
        ),
        preserveActivity: false,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Não foi possível salvar. Tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.game == null ? 'Adicionar à biblioteca' : 'Editar jogo',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cadastre seus jogos manualmente. Use um link de inicialização da biblioteca de origem ou um executável local.',
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _title,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: 'Nome do jogo'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Informe o nome do jogo.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _source,
                  enabled: !_saving,
                  decoration: InputDecoration(
                    labelText: 'Plataforma / biblioteca',
                    helperText: 'Selecione uma loja na seta ou digite outra.',
                    helperMaxLines: 2,
                    suffixIcon: PopupMenuButton<String>(
                      tooltip: 'Selecionar plataforma',
                      enabled: !_saving,
                      icon: const Icon(Icons.arrow_drop_down),
                      onSelected: (value) =>
                          setState(() => _source.text = value),
                      itemBuilder: (_) => [
                        for (final source in [
                          'Steam',
                          'Epic Games',
                          'Xbox Store',
                          'EA',
                          'Ubisoft Connect',
                          'GOG',
                          'Android',
                          'iOS',
                        ])
                          PopupMenuItem(value: source, child: Text(source)),
                      ],
                    ),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Informe a plataforma.'
                      : null,
                ),
                const SizedBox(height: 16),
                if (supportsLocalGames || _local)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Executável ou atalho local'),
                    subtitle: Text(
                      supportsLocalGames
                          ? 'Iniciar um jogo instalado no computador'
                          : 'A execução local requer um computador',
                    ),
                    value: _local,
                    onChanged: _saving || (!supportsLocalGames && !_local)
                        ? null
                        : (value) => setState(() => _local = value),
                  ),
                TextFormField(
                  controller: _target,
                  enabled: !_saving,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: _local
                        ? 'Caminho completo do executável ou atalho'
                        : 'Link de inicialização',
                    helperText: _local
                        ? r'Arquivo .exe ou atalho .lnk do Windows. Informe o caminho completo, sem aspas ou argumentos.'
                        : 'Cole o destino do atalho fornecido pelo launcher. Links de loja abrem a página de compra.',
                    helperMaxLines: 3,
                  ),
                  validator: (v) =>
                      LibraryGame.validateTarget(v ?? '', local: _local),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _coverUrl,
                  enabled: !_saving,
                  autocorrect: false,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL da capa (opcional)',
                    hintText: 'https://...',
                    helperText:
                        'Deixe em branco para buscar a capa automaticamente.',
                  ),
                  validator: LibraryGame.validateCoverUrl,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        value: _backlogStatus,
                        decoration: const InputDecoration(
                          labelText: 'Status no Backlog',
                        ),
                        items: const [
                          DropdownMenuItem(value: null, child: Text('Nenhum')),
                          DropdownMenuItem(
                            value: 'playing',
                            child: Text('🟢 Jogando'),
                          ),
                          DropdownMenuItem(
                            value: 'backlog',
                            child: Text('🟡 Backlog'),
                          ),
                          DropdownMenuItem(
                            value: 'completed',
                            child: Text('🏆 Zerado'),
                          ),
                          DropdownMenuItem(
                            value: 'abandoned',
                            child: Text('⏸️ Pausado'),
                          ),
                        ],
                        onChanged: _saving
                            ? null
                            : (v) => setState(() => _backlogStatus = v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _playtimeHours,
                        enabled: !_saving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Tempo de jogo (horas)',
                          hintText: 'Ex: 15.5',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _launchArgs,
                  enabled: !_saving,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Argumentos de inicialização (opcional)',
                    hintText: 'Ex: -dx11 -novid --fps-limit=60',
                    helperText:
                        'Parâmetros extras enviados para o executável ao iniciar.',
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'O launcher correspondente deve estar instalado e conectado à sua conta. Adicionar aqui não instala nem compra o jogo.',
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Salvando…' : 'Salvar jogo'),
        ),
      ],
    ),
  );
}
