import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'window_controller.dart';

/// Barra de título moderna e integrada com os faróis clássicos do macOS.
class MacTitleBar extends StatefulWidget implements PreferredSizeWidget {
  const MacTitleBar({
    super.key,
    required this.title,
    this.showBackButton = false,
    this.onBack,
    this.isGemmaInstalled = false,
    this.isCatalog = true,
    this.actions = const [],
  });

  final String title;
  final bool showBackButton;
  final VoidCallback? onBack;
  final bool isGemmaInstalled;
  final bool isCatalog;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(42);

  @override
  State<MacTitleBar> createState() => _MacTitleBarState();
}

class _MacTitleBarState extends State<MacTitleBar> {
  bool isHoveringFarois = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      decoration: const BoxDecoration(
        color: AppTheme.background,
        border: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(width: 14),

          // Faróis do Mac (Close, Minimize, Maximize)
          MouseRegion(
            onEnter: (_) => setState(() => isHoveringFarois = true),
            onExit: (_) => setState(() => isHoveringFarois = false),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildFarol(
                  tooltip: 'Fechar',
                  baseColor: const Color(0xFFFF5F56),
                  borderColor: const Color(0xFFE0443E),
                  glyphColor: const Color(0xFF4D0000),
                  icon: Icons.close_rounded,
                  onTap: WindowController.close,
                ),
                const SizedBox(width: 8),
                _buildFarol(
                  tooltip: 'Minimizar',
                  baseColor: const Color(0xFFFFBD2E),
                  borderColor: const Color(0xFFDEA123),
                  glyphColor: const Color(0xFF5A3E00),
                  icon: Icons.remove_rounded,
                  onTap: WindowController.minimize,
                ),
                const SizedBox(width: 8),
                _buildFarol(
                  tooltip: 'Maximizar / Restaurar',
                  baseColor: const Color(0xFF27C93F),
                  borderColor: const Color(0xFF1AAB29),
                  glyphColor: const Color(0xFF004505),
                  icon: Icons.unfold_more_rounded,
                  onTap: WindowController.toggleMaximize,
                ),
              ],
            ),
          ),

          const SizedBox(width: 16),

          // Botão de Voltar (se em editor ou sub-páginas)
          if (widget.showBackButton) ...[
            IconButton(
              tooltip: 'Voltar',
              iconSize: 18,
              splashRadius: 16,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary),
            ),
            const SizedBox(width: 8),
          ],

          // Ícone e Título do App
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Image.asset(
              'assets/branding/app_icon.png',
              width: 18,
              height: 18,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            widget.title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: AppTheme.textPrimary,
            ),
          ),

          // Pill de Status do Gemma
          if (widget.isCatalog) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: widget.isGemmaInstalled
                    ? AppTheme.primary.withValues(alpha: 0.12)
                    : Colors.orangeAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: widget.isGemmaInstalled
                      ? AppTheme.primary.withValues(alpha: 0.3)
                      : Colors.orangeAccent.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.isGemmaInstalled
                          ? AppTheme.primary
                          : Colors.orangeAccent,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.isGemmaInstalled ? 'Gemma pronto' : 'Offline',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: widget.isGemmaInstalled
                          ? AppTheme.primary
                          : Colors.orangeAccent,
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Área Central Arrastável (Move a janela ao clicar e arrastar, maximiza no duplo clique)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => WindowController.startDragging(),
              onDoubleTap: WindowController.toggleMaximize,
              child: Container(
                height: 42,
                color: Colors.transparent,
              ),
            ),
          ),

          // Ações do Lado Direito
          Row(
            mainAxisSize: MainAxisSize.min,
            children: widget.actions,
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildFarol({
    required String tooltip,
    required Color baseColor,
    required Color borderColor,
    required Color glyphColor,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 12.5,
          height: 12.5,
          decoration: BoxDecoration(
            color: baseColor,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: 0.6),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 1,
                offset: const Offset(0, 0.5),
              ),
            ],
          ),
          child: Center(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 120),
              opacity: isHoveringFarois ? 1.0 : 0.0,
              child: Icon(
                icon,
                size: 8,
                color: glyphColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
