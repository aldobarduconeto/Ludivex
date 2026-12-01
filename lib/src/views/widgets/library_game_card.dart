import 'package:flutter/material.dart';

import '../../models/library_game.dart';

class LibraryPlatformStyle {
  const LibraryPlatformStyle({
    required this.shortLabel,
    required this.icon,
    required this.tint,
  });

  final String shortLabel;
  final IconData icon;
  final Color tint;

  static LibraryPlatformStyle resolve(
    String source,
    ColorScheme colors, {
    bool local = false,
    bool android = false,
  }) {
    final s = source.trim().toLowerCase();
    if (s.contains('steam')) {
      return const LibraryPlatformStyle(
        shortLabel: 'Steam',
        icon: Icons.desktop_windows_rounded,
        tint: Color(0xFF8FA7FF),
      );
    }
    if (s.contains('epic')) {
      return const LibraryPlatformStyle(
        shortLabel: 'Epic',
        icon: Icons.bolt_rounded,
        tint: Color(0xFFF5B85A),
      );
    }
    if (s.contains('ubisoft') || s.contains('uplay')) {
      return const LibraryPlatformStyle(
        shortLabel: 'Ubisoft',
        icon: Icons.blur_circular_rounded,
        tint: Color(0xFFAD94FF),
      );
    }
    if (s == 'ea' || s.startsWith('ea ') || s.contains('origin')) {
      return const LibraryPlatformStyle(
        shortLabel: 'EA',
        icon: Icons.sports_esports_outlined,
        tint: Color(0xFFFF6969),
      );
    }
    if (s.contains('xbox') || s.contains('microsoft')) {
      return const LibraryPlatformStyle(
        shortLabel: 'Xbox',
        icon: Icons.gamepad_rounded,
        tint: Color(0xFF45C96B),
      );
    }
    if (s.contains('gog')) {
      return const LibraryPlatformStyle(
        shortLabel: 'GOG',
        icon: Icons.album_rounded,
        tint: Color(0xFFC678FF),
      );
    }
    if (s.contains('amazon')) {
      return const LibraryPlatformStyle(
        shortLabel: 'Amazon',
        icon: Icons.shopping_bag_outlined,
        tint: Color(0xFF42B8E0),
      );
    }
    if (s.contains('playstation') || s.contains('psn')) {
      return const LibraryPlatformStyle(
        shortLabel: 'PSN',
        icon: Icons.sports_esports_rounded,
        tint: Color(0xFF3988FF),
      );
    }
    if (s.contains('nintendo')) {
      return const LibraryPlatformStyle(
        shortLabel: 'Nintendo',
        icon: Icons.videogame_asset_outlined,
        tint: Color(0xFFFF525A),
      );
    }
    if (android || s.contains('android')) {
      return const LibraryPlatformStyle(
        shortLabel: 'Android',
        icon: Icons.android_rounded,
        tint: Color(0xFF45C96B),
      );
    }
    if (s == 'ios' || s.contains('iphone') || s.contains('ipad')) {
      return const LibraryPlatformStyle(
        shortLabel: 'iOS',
        icon: Icons.phone_iphone_rounded,
        tint: Color(0xFF9FD4F6),
      );
    }
    return LibraryPlatformStyle(
      shortLabel: source.trim().isEmpty ? 'Local' : source.trim(),
      icon: local ? Icons.computer_rounded : Icons.rocket_launch_outlined,
      tint: colors.primary,
    );
  }
}

class LibraryGameCard extends StatefulWidget {
  const LibraryGameCard({
    super.key,
    required this.game,
    required this.busy,
    required this.unavailableLabel,
    required this.onPlay,
    required this.onDetails,
    required this.onFavorite,
    required this.onEdit,
    required this.onRemove,
    this.onPickCover,
    this.coverUrl,
    this.loadingCover = false,
    this.installAction = false,
    this.compact = false,
  });

  final LibraryGame game;
  final bool busy;
  final String? unavailableLabel;
  final VoidCallback onPlay, onDetails, onFavorite;
  final VoidCallback? onEdit, onRemove, onPickCover;
  final String? coverUrl;
  final bool loadingCover;
  final bool installAction;
  final bool compact;

  @override
  State<LibraryGameCard> createState() => _LibraryGameCardState();
}

class _LibraryGameCardState extends State<LibraryGameCard> {
  bool _hovered = false;

  String _subtitleText(bool android) {
    if (widget.unavailableLabel != null) return widget.unavailableLabel!;
    if (widget.installAction) return 'Para instalar';
    final parts = <String>[];
    if (widget.game.backlogLabel != null) {
      parts.add(widget.game.backlogLabel!);
    }
    if (widget.game.playtimeMinutes > 0) {
      parts.add(widget.game.formattedPlaytime);
    }
    if (parts.isNotEmpty) return parts.join(' · ');
    final last = widget.game.lastLaunchedAt;
    if (last != null) {
      final diff = DateTime.now().difference(last.toLocal());
      if (diff.inMinutes < 60) return 'Jogado agora';
      if (diff.inHours < 24) return 'Jogado hoje';
      if (diff.inDays == 1) return 'Jogado ontem';
      if (diff.inDays < 30) return 'Há ${diff.inDays} dias';
    }
    if (android) return 'Android';
    if (widget.game.local) return 'Executável local';
    return widget.game.source;
  }

  String _initials(String title) {
    final words = title
        .replaceAll(RegExp(r'[^A-Za-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      return words.first
          .substring(0, words.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  Widget _buildFallbackPoster(
    ColorScheme c,
    LibraryPlatformStyle style, {
    bool small = false,
  }) {
    final topColor = Color.lerp(const Color(0xFF1A1D26), style.tint, 0.24)!;
    final midColor = Color.lerp(const Color(0xFF14161D), style.tint, 0.10)!;
    const bottomColor = Color(0xFF0E1016);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.55, 1.0],
          colors: [topColor, midColor, bottomColor],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!small) ...[
            Positioned(
              right: -34,
              top: -26,
              child: Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      style.tint.withValues(alpha: 0.22),
                      style.tint.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -28,
              bottom: 42,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      c.primary.withValues(alpha: 0.14),
                      c.primary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ],
          Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: small ? 0 : 42),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: small ? 28 : 56,
                    height: small ? 28 : 56,
                    decoration: BoxDecoration(
                      color: style.tint.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(small ? 8 : 16),
                      border: Border.all(
                        color: style.tint.withValues(alpha: 0.32),
                      ),
                    ),
                    child: Center(
                      child: small
                          ? Icon(style.icon, color: style.tint, size: 15)
                          : Text(
                              _initials(widget.game.title),
                              style: TextStyle(
                                color: style.tint,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                    ),
                  ),
                  if (!small && widget.loadingCover) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.6,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Capa…',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverImage(
    ColorScheme c,
    LibraryPlatformStyle style, {
    bool small = false,
  }) {
    final fallback = _buildFallbackPoster(c, style, small: small);
    final url = widget.coverUrl;
    if (url == null || url.isEmpty) return fallback;
    return Image.network(
      url,
      fit: BoxFit.cover,
      cacheWidth: small ? 140 : 528,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            fallback,
            AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOut,
              child: child,
            ),
          ],
        );
      },
      errorBuilder: (_, _, _) => fallback,
    );
  }

  Widget _buildOptionsMenu(ColorScheme c, {bool overlay = false}) {
    return PopupMenuButton<String>(
      tooltip: 'Opções de ${widget.game.title}',
      padding: EdgeInsets.zero,
      onSelected: (value) {
        switch (value) {
          case 'details':
            widget.onDetails();
          case 'cover':
            widget.onPickCover?.call();
          case 'edit':
            widget.onEdit?.call();
          case 'remove':
            widget.onRemove?.call();
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'details',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.info_outline_rounded, size: 18),
            title: Text('Detalhes'),
          ),
        ),
        if (widget.onPickCover != null)
          const PopupMenuItem(
            value: 'cover',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.photo_library_outlined, size: 18),
              title: Text('Escolher capa'),
            ),
          ),
        if (widget.onEdit != null)
          const PopupMenuItem(
            value: 'edit',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.edit_outlined, size: 18),
              title: Text('Editar jogo'),
            ),
          ),
        if (widget.onRemove != null)
          PopupMenuItem(
            value: 'remove',
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: c.error,
              ),
              title: Text(
                'Remover da biblioteca',
                style: TextStyle(color: c.error),
              ),
            ),
          ),
      ],
      child: overlay
          ? AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: _hovered ? 0.72 : 0.45),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: _hovered ? 0.22 : 0.12),
                ),
              ),
              child: const Icon(
                Icons.more_vert_rounded,
                size: 16,
                color: Colors.white,
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                Icons.more_vert_rounded,
                size: 20,
                color: c.onSurfaceVariant,
              ),
            ),
    );
  }

  Widget _buildListTileCard(
    BuildContext context,
    ThemeData theme,
    ColorScheme c,
    LibraryPlatformStyle style,
    bool android,
  ) {
    final disabled = widget.busy || widget.unavailableLabel != null;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: _hovered ? c.surfaceContainerLow : c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered
                ? c.primary.withValues(alpha: 0.55)
                : c.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onDetails,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox(
                      width: 46,
                      height: 62,
                      child: _buildCoverImage(c, style, small: true),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.game.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.1,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: style.tint.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(style.icon, size: 12, color: style.tint),
                                  const SizedBox(width: 4),
                                  Text(
                                    widget.game.source,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: style.tint,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _subtitleText(android),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: widget.game.favorite
                        ? 'Remover dos favoritos'
                        : 'Favoritar',
                    onPressed: widget.onFavorite,
                    color: widget.game.favorite
                        ? const Color(0xFFF5B85A)
                        : c.onSurfaceVariant,
                    icon: Icon(
                      widget.game.favorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    height: 36,
                    child: widget.installAction
                        ? FilledButton.tonalIcon(
                            onPressed: disabled ? null : widget.onPlay,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: Icon(
                              widget.busy
                                  ? Icons.hourglass_top
                                  : Icons.download_rounded,
                              size: 16,
                            ),
                            label: Text(widget.busy ? 'Abrindo…' : 'Instalar'),
                          )
                        : FilledButton.icon(
                            onPressed: disabled ? null : widget.onPlay,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: Icon(
                              widget.busy
                                  ? Icons.hourglass_top
                                  : Icons.play_arrow_rounded,
                              size: 18,
                            ),
                            label: Text(widget.busy ? 'Iniciando…' : 'Jogar'),
                          ),
                  ),
                  const SizedBox(width: 2),
                  _buildOptionsMenu(c),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final android = LibraryGame.androidPackage(widget.game.target) != null;
    final style = LibraryPlatformStyle.resolve(
      widget.game.source,
      c,
      local: widget.game.local,
      android: android,
    );

    if (widget.compact) {
      return _buildListTileCard(context, theme, c, style, android);
    }

    final disabled = widget.busy || widget.unavailableLabel != null;
    final hasCover = widget.coverUrl != null && widget.coverUrl!.isNotEmpty;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: const Color(0xFF111319),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? c.primary.withValues(alpha: 0.9)
                : c.outlineVariant.withValues(alpha: 0.36),
            width: _hovered ? 1.5 : 1,
          ),
          boxShadow: [
            if (_hovered)
              BoxShadow(
                color: c.primary.withValues(alpha: 0.22),
                blurRadius: 22,
                spreadRadius: -2,
                offset: const Offset(0, 10),
              )
            else
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Full-bleed poster with hover zoom and tap-to-details
                InkWell(
                  onTap: widget.onDetails,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedScale(
                        scale: _hovered && hasCover ? 1.05 : 1.0,
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        child: _buildCoverImage(c, style),
                      ),
                      // Cinematic multi-stop vignette for text legibility
                      const Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0.0, 0.22, 0.50, 0.78, 1.0],
                                colors: [
                                  Color(0x52000000),
                                  Color(0x00000000),
                                  Color(0x14080A10),
                                  Color(0xC2090B11),
                                  Color(0xF5090B11),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Top-left platform badge pill
                Positioned(
                  top: 10,
                  left: 10,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xBD0D0F16),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: style.tint,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            style.shortLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Top-right favorite + options overlay pills
                Positioned(
                  top: 8,
                  right: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedOpacity(
                        opacity: widget.game.favorite || _hovered ? 1.0 : 0.75,
                        duration: const Duration(milliseconds: 160),
                        child: Tooltip(
                          message: widget.game.favorite
                              ? 'Remover dos favoritos'
                              : 'Favoritar',
                          child: InkWell(
                            onTap: widget.onFavorite,
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(
                                  alpha: widget.game.favorite
                                      ? 0.72
                                      : (_hovered ? 0.72 : 0.45),
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: widget.game.favorite
                                      ? const Color(
                                          0xFFF5B85A,
                                        ).withValues(alpha: 0.6)
                                      : Colors.white.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Icon(
                                widget.game.favorite
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                size: 16,
                                color: widget.game.favorite
                                    ? const Color(0xFFF5B85A)
                                    : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      _buildOptionsMenu(c, overlay: true),
                    ],
                  ),
                ),

                // Bottom info + instant 1-click circular Play button
                Positioned(
                  left: 12,
                  right: 10,
                  bottom: 11,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: IgnorePointer(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.game.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                  letterSpacing: -0.15,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x99000000),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  if (widget.installAction || widget.game.local)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 4),
                                      child: Icon(
                                        widget.installAction
                                            ? Icons.download_rounded
                                            : Icons.folder_outlined,
                                        size: 11,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      _subtitleText(android),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: widget.busy
                            ? 'Iniciando…'
                            : widget.unavailableLabel ??
                                  (widget.installAction
                                      ? 'Ver instalação'
                                      : 'Jogar ${widget.game.title}'),
                        child: AnimatedScale(
                          scale: _hovered && !disabled ? 1.08 : 1.0,
                          duration: const Duration(milliseconds: 160),
                          child: Material(
                            color: disabled
                                ? Colors.white.withValues(alpha: 0.14)
                                : widget.installAction
                                ? c.secondaryContainer
                                : c.primary,
                            shape: const CircleBorder(),
                            elevation: _hovered && !disabled ? 6 : 2,
                            shadowColor: c.primary.withValues(alpha: 0.55),
                            child: InkWell(
                              onTap: disabled ? null : widget.onPlay,
                              customBorder: const CircleBorder(),
                              child: SizedBox(
                                width: 38,
                                height: 38,
                                child: widget.busy
                                    ? Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: c.onPrimary,
                                        ),
                                      )
                                    : Icon(
                                        widget.installAction
                                            ? Icons.download_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 21,
                                        color: disabled
                                            ? Colors.white54
                                            : widget.installAction
                                            ? c.onSecondaryContainer
                                            : c.onPrimary,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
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
