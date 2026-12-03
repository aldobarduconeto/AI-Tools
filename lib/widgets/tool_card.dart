import 'package:material_ui/material_ui.dart';
import '../models/tool_definitions.dart';
import '../theme/app_theme.dart';

/// Card de ferramenta moderno, limpo e com feedback interativo.
class ToolCard extends StatelessWidget {
  const ToolCard({
    super.key,
    required this.tool,
    required this.accent,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final Tool tool;
  final Color accent;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        hoverColor: accent.withValues(alpha: 0.05),
        splashColor: accent.withValues(alpha: 0.1),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Ícone com fundo com gradiente e tonalidade da categoria
              Container(
              width: 48,
              height: 48,
                decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accent.withValues(alpha: 0.2),
                    accent.withValues(alpha: 0.07),
                  ],
                ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                  color: accent.withValues(alpha: 0.28),
                  ),
                ),
                child: Icon(tool.icon, color: accent, size: 22),
              ),
              const SizedBox(width: 14),
              // Textos
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tool.cardTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tool.cardDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              // Botão de Favorito
              IconButton(
                tooltip: isFavorite ? 'Remover dos favoritos' : 'Favoritar',
                onPressed: onToggleFavorite,
                iconSize: 20,
                color: isFavorite ? accent : AppTheme.textMuted,
                splashRadius: 18,
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
