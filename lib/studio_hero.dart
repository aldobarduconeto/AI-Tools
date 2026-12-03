import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';

/// Banner de destaque refinado e moderno para as seções de ferramentas.
class StudioHero extends StatelessWidget {
  const StudioHero({
    super.key,
    required this.title,
    required this.description,
    required this.index,
    required this.accent,
    this.label,
  });

  final String title;
  final String description;
  final int index;
  final Color accent;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.surfaceElevated,
            Color.lerp(AppTheme.surfaceCard, accent, 0.08)!,
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(painter: _StudioPattern(index, accent)),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 18 : 24,
                compact ? 18 : 22,
                compact ? 18 : 24,
                compact ? 20 : 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accent.withValues(alpha: 0.25)),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            label ?? 'ESTÚDIO 0${index + 1}',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              fontSize: 10.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: compact ? 25 : 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.0,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: compact ? 13.5 : 14.5,
                      fontWeight: FontWeight.w400,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudioPattern extends CustomPainter {
  const _StudioPattern(this.index, this.accent);

  final int index;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = accent.withValues(alpha: 0.08)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final origin = Offset(size.width - 20, size.height * 0.4);
    final rotated = index == 1;

    if (rotated) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.rotate(math.pi / 4);
    }

    for (var ring = 0; ring < 7; ring++) {
      final radius = 28.0 + ring * 16;
      if (rotated) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCircle(center: Offset.zero, radius: radius),
            const Radius.circular(12),
          ),
          ink,
        );
      } else if (index == 2) {
        final path = Path();
        for (var x = 0; x <= 160; x += 4) {
          final y =
              origin.dy + (ring - 3) * 12 + math.sin(x / 14 + ring / 2.5) * 14;
          final dx = origin.dx - 140 + x;
          if (x == 0) {
            path.moveTo(dx, y);
          } else {
            path.lineTo(dx, y);
          }
        }
        canvas.drawPath(path, ink);
      } else if (index == 3) {
        // Padrão geométrico de código / brackets angulares
        final path = Path();
        final offset = ring * 18.0;
        final w = 24.0 + ring * 12.0;
        final h = 32.0 + ring * 14.0;
        final cx = origin.dx - 70 - offset;
        final cy = origin.dy;
        // Desenha chevrons estilo < / >
        path.moveTo(cx + w, cy - h);
        path.lineTo(cx, cy);
        path.lineTo(cx + w, cy + h);
        canvas.drawPath(path, ink);
      } else {
        canvas.drawCircle(origin, radius, ink);
      }
    }

    if (rotated) canvas.restore();
  }

  @override
  bool shouldRepaint(_StudioPattern oldDelegate) =>
      oldDelegate.index != index || oldDelegate.accent != accent;
}
