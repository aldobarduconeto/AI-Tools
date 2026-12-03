import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Balão de mensagem moderno para a conversa local com o Gemma.
class ChatBubble extends StatefulWidget {
  const ChatBubble({
    super.key,
    required this.speaker,
    required this.text,
    this.isPending = false,
  });

  final String speaker;
  final String text;
  final bool isPending;

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble> {
  bool _copied = false;

  void _copyToClipboard() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (mounted) {
      setState(() => _copied = true);
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _copied = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final fromUser = widget.speaker == 'Você';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            fromUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!fromUser) ...[
            _avatar(
              icon: Icons.auto_awesome,
              color: AppTheme.primary,
              bg: AppTheme.primaryContainer,
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Container(
                decoration: BoxDecoration(
                  color: fromUser
                      ? const Color(0xFF132B20)
                      : AppTheme.surfaceCard,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(AppTheme.radiusMedium),
                    topRight: const Radius.circular(AppTheme.radiusMedium),
                    bottomLeft: Radius.circular(
                      fromUser ? AppTheme.radiusMedium : 4,
                    ),
                    bottomRight: Radius.circular(
                      fromUser ? 4 : AppTheme.radiusMedium,
                    ),
                  ),
                  border: Border.all(
                    color: fromUser
                        ? AppTheme.primary.withValues(alpha: 0.3)
                        : AppTheme.border,
                  ),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Cabeçalho do balão
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.speaker,
                          style: TextStyle(
                            color: fromUser
                                ? AppTheme.primary
                                : AppTheme.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (!fromUser) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Gemma 4 E2B',
                              style: TextStyle(
                                color: AppTheme.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Conteúdo do texto
                    SelectableText(
                      widget.text,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 14.5,
                        height: 1.5,
                      ),
                    ),
                    // Barra de ações discreta para respostas do assistente
                    if (!fromUser && !widget.isPending && widget.text.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          InkWell(
                            onTap: _copyToClipboard,
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _copied
                                        ? Icons.check_rounded
                                        : Icons.copy_rounded,
                                    size: 14,
                                    color: _copied
                                        ? AppTheme.primary
                                        : AppTheme.textMuted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _copied ? 'Copiado' : 'Copiar',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: _copied
                                          ? AppTheme.primary
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (fromUser) ...[
            const SizedBox(width: 12),
            _avatar(
              icon: Icons.person_outline_rounded,
              color: AppTheme.textPrimary,
              bg: AppTheme.surfaceElevated,
            ),
          ],
        ],
      ),
    );
  }

  Widget _avatar({
    required IconData icon,
    required Color color,
    required Color bg,
  }) =>
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border),
        ),
        child: Icon(icon, size: 16, color: color),
      );
}
