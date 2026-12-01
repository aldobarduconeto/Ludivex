import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

bool get hasDesktopTopBar =>
    !kIsWeb &&
    const [
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    ].contains(defaultTargetPlatform);

class MacOSTrafficLights extends StatefulWidget {
  const MacOSTrafficLights({super.key});

  @override
  State<MacOSTrafficLights> createState() => _MacOSTrafficLightsState();
}

class _MacOSTrafficLightsState extends State<MacOSTrafficLights> {
  static const _window = MethodChannel('ludivex/window');
  bool _hovered = false;

  Future<void> _windowAction(String method) async {
    await _window.invokeMethod<void>(method);
  }

  Widget _button({
    required Color color,
    required Color hoverBorderColor,
    required IconData hoverIcon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 350),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: _hovered ? hoverBorderColor : color.withValues(alpha: 0.35),
                width: 0.75,
              ),
            ),
            child: AnimatedOpacity(
              opacity: _hovered ? 0.95 : 0.0,
              duration: const Duration(milliseconds: 140),
              child: Icon(
                hoverIcon,
                size: 7.5,
                color: Colors.black.withValues(alpha: 0.75),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(
            color: const Color(0xFFFF5F56),
            hoverBorderColor: const Color(0xFFE0443E),
            hoverIcon: Icons.close_rounded,
            tooltip: 'Fechar janela',
            onTap: () => _windowAction('close'),
          ),
          _button(
            color: const Color(0xFFFFBD2E),
            hoverBorderColor: const Color(0xFFDEA123),
            hoverIcon: Icons.remove_rounded,
            tooltip: 'Minimizar janela',
            onTap: () => _windowAction('minimize'),
          ),
          _button(
            color: const Color(0xFF27C93F),
            hoverBorderColor: const Color(0xFF1AAB29),
            hoverIcon: Icons.add_rounded,
            tooltip: 'Maximizar ou restaurar',
            onTap: () => _windowAction('maximize'),
          ),
        ],
      ),
    );
  }
}

class DesktopTopBar extends StatefulWidget {
  const DesktopTopBar({
    super.key,
    required this.child,
    required this.onStores,
    required this.onRefresh,
    required this.onRandomGame,
  });

  final Widget child;
  final VoidCallback? onStores, onRefresh, onRandomGame;

  @override
  State<DesktopTopBar> createState() => _DesktopTopBarState();
}

class _DesktopTopBarState extends State<DesktopTopBar> {
  static const _window = MethodChannel('ludivex/window');

  Future<void> _windowAction(String method) async {
    await _window.invokeMethod<void>(method);
  }

  Widget _toolButton(String label, IconData icon, VoidCallback? onPressed) =>
      IconButton(
        tooltip: label,
        iconSize: 15,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(5),
        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        icon: Icon(icon),
        onPressed: onPressed,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Overlay.wrap(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              // Liquid glass compact header (macOS Window Chrome)
              ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF090B10).withValues(alpha: 0.94)
                          : const Color(0xFFE8E8EE).withValues(alpha: 0.88),
                      border: Border(
                        bottom: BorderSide(
                          color: isDark
                              ? const Color(0xFF1E2433)
                              : Colors.black.withValues(alpha: 0.09),
                          width: 1.0,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 14),
                        // macOS Traffic Light dots
                        const MacOSTrafficLights(),
                        const SizedBox(width: 14),
                        // Window drag area with subtle centered title
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onDoubleTap: () => _windowAction('maximize'),
                            onPanStart: (_) => _windowAction('drag'),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.asset(
                                    'assets/branding/app_icon.png',
                                    width: 15,
                                    height: 15,
                                    cacheWidth: 45,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    'LUDIVEX',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2,
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.85),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Quick tools
                        _toolButton(
                          'Lojas e compatibilidade',
                          Icons.storefront_outlined,
                          widget.onStores,
                        ),
                        _toolButton(
                          'Sortear jogo da biblioteca',
                          Icons.casino_outlined,
                          widget.onRandomGame,
                        ),
                        _toolButton(
                          'Atualizar ofertas',
                          Icons.sync_rounded,
                          widget.onRefresh,
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(child: widget.child),
            ],
          ),
          if (defaultTargetPlatform == TargetPlatform.linux) ...[
            _edge(
              1,
              SystemMouseCursors.resizeUp,
              top: 0,
              left: 6,
              right: 6,
              height: 4,
            ),
            _edge(
              6,
              SystemMouseCursors.resizeDown,
              bottom: 0,
              left: 6,
              right: 6,
              height: 4,
            ),
            _edge(
              3,
              SystemMouseCursors.resizeLeft,
              left: 0,
              top: 6,
              bottom: 6,
              width: 4,
            ),
            _edge(
              4,
              SystemMouseCursors.resizeRight,
              right: 0,
              top: 6,
              bottom: 6,
              width: 4,
            ),
            _edge(
              0,
              SystemMouseCursors.resizeUpLeft,
              top: 0,
              left: 0,
              width: 6,
              height: 6,
            ),
            _edge(
              2,
              SystemMouseCursors.resizeUpRight,
              top: 0,
              right: 0,
              width: 6,
              height: 6,
            ),
            _edge(
              5,
              SystemMouseCursors.resizeDownLeft,
              bottom: 0,
              left: 0,
              width: 6,
              height: 6,
            ),
            _edge(
              7,
              SystemMouseCursors.resizeDownRight,
              bottom: 0,
              right: 0,
              width: 6,
              height: 6,
            ),
          ],
        ],
      ),
    );
  }

  Widget _edge(
    int edge,
    MouseCursor cursor, {
    double? left,
    top,
    right,
    bottom,
    width,
    height,
  }) => Positioned(
    left: left,
    top: top,
    right: right,
    bottom: bottom,
    width: width,
    height: height,
    child: MouseRegion(
      cursor: cursor,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (event.buttons == kPrimaryMouseButton)
            _windowAction('resize$edge');
        },
      ),
    ),
  );
}
