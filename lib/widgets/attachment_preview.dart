import 'package:material_ui/material_ui.dart';
import '../attachment.dart';
import '../theme/app_theme.dart';

/// Card de pré-visualização moderna de arquivos anexados (imagens, vídeos, áudio, documentos).
class AttachmentPreview extends StatelessWidget {
  const AttachmentPreview({
    super.key,
    required this.attachment,
    required this.onRemove,
    this.compact = false,
  });

  final Attachment attachment;
  final VoidCallback? onRemove;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final kind = attachment.kind;
    final hasImageBytes = (kind == AttachmentKind.image || kind == AttachmentKind.video) &&
        attachment.parts.isNotEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: EdgeInsets.all(compact ? 6 : 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          // Miniatura ou ícone estilizado
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: hasImageBytes
                ? Image.memory(
                    attachment.parts.first,
                    width: compact ? 36 : 48,
                    height: compact ? 36 : 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _fallbackIcon(kind, compact),
                  )
                : _fallbackIcon(kind, compact),
          ),
          const SizedBox(width: 10),
          // Informações do arquivo
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  attachment.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _kindLabel(kind),
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              color: AppTheme.textSecondary,
              hoverColor: Colors.redAccent.withValues(alpha: 0.1),
              tooltip: 'Remover anexo',
              onPressed: onRemove,
            ),
          ],
        ],
      ),
    );
  }

  Widget _fallbackIcon(AttachmentKind kind, bool compact) {
    final (icon, color) = switch (kind) {
      AttachmentKind.image => (Icons.image_outlined, AppTheme.mediaAccent),
      AttachmentKind.video => (Icons.videocam_outlined, AppTheme.mediaAccent),
      AttachmentKind.audio => (Icons.graphic_eq_rounded, AppTheme.audioAccent),
      AttachmentKind.document => (Icons.description_outlined, AppTheme.textAccent),
    };

    return Container(
      width: compact ? 36 : 48,
      height: compact ? 36 : 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, color: color, size: compact ? 20 : 24),
    );
  }

  String _kindLabel(AttachmentKind kind) => switch (kind) {
    AttachmentKind.image => 'Imagem',
    AttachmentKind.video => 'Vídeo (quadro)',
    AttachmentKind.audio => 'Áudio',
    AttachmentKind.document => 'Documento de texto',
  };
}
