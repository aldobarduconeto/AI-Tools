import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'window_controller.dart';

/// Barra de título integrada ao app, usada em todas as plataformas desktop.
class AppTitleBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTitleBar({
    super.key,
    this.showBackButton = false,
    this.onBack,
    this.actions = const [],
  });

  final bool showBackButton;
  final VoidCallback? onBack;
  final List<Widget> actions;

  double get height => WindowController.isDesktop ? 40 : 56;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (details) =>
                  WindowController.startDragging(details.globalPosition),
              onDoubleTap: WindowController.toggleMaximize,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                  if (WindowController.isDesktop)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                    _TrafficLight(
                      tooltip: 'Ocultar em segundo plano',
                      color: const Color(0xFFFF5F56),
                      border: const Color(0xFFE0443E),
                      glyph: const Color(0xFF4D0000),
                      icon: Icons.close_rounded,
                      onTap: WindowController.close,
                    ),
                    const SizedBox(width: 8),
                    _TrafficLight(
                      tooltip: 'Minimizar',
                      color: const Color(0xFFFFBD2E),
                      border: const Color(0xFFDEA123),
                      glyph: const Color(0xFF5A3E00),
                      icon: Icons.remove_rounded,
                      onTap: WindowController.minimize,
                    ),
                    const SizedBox(width: 8),
                    _TrafficLight(
                      tooltip: 'Maximizar ou restaurar',
                      color: const Color(0xFF27C93F),
                      border: const Color(0xFF1AAB29),
                      glyph: const Color(0xFF004505),
                      icon: Icons.unfold_more_rounded,
                      onTap: WindowController.toggleMaximize,
                    ),
                      ],
                    ),
                if (showBackButton) ...[
                  const SizedBox(width: 14),
                  IconButton(
                    tooltip: 'Voltar',
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back_rounded, size: 17),
                    color: AppTheme.textPrimary,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                  ),
                ],
                const Spacer(),
                Row(mainAxisSize: MainAxisSize.min, children: actions),
              ],
            ),
          ),
          if (WindowController.isDesktop)
            IgnorePointer(
              child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.asset(
                      'assets/branding/app_icon.png',
                      width: 14,
                      height: 14,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'AI TOOLS',
                    style: TextStyle(
                      color: Color(0xFFD6D9E0),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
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

class _TrafficLight extends StatefulWidget {
  const _TrafficLight({
    required this.tooltip,
    required this.color,
    required this.border,
    required this.glyph,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final Color color;
  final Color border;
  final Color glyph;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_TrafficLight> createState() => _TrafficLightState();
}

class _TrafficLightState extends State<_TrafficLight> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: widget.tooltip,
    waitDuration: const Duration(milliseconds: 500),
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SizedBox(
          width: 13,
          height: 22,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
                border: Border.all(color: widget.border, width: 0.6),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 1,
                    offset: const Offset(0, 0.5),
                  ),
                ],
              ),
              child: Center(
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 100),
                  opacity: hovered ? 1 : 0,
                  child: Icon(widget.icon, size: 8, color: widget.glyph),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
