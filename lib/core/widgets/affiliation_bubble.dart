import 'package:flutter/material.dart';

import '../icons.dart';
import '../theme.dart';

/// 글 · 모임이 어느 소속에 공개되었는지 보이는 작은 말풍선 (왼쪽 아래에 꼬리).
/// 소속이 여럿이면 "청년부 외 2"처럼 줄이고, 길게 누르면 전체 이름이 보인다. 비어 있으면 아무것도 없다.
class AffiliationBubble extends StatelessWidget {
  const AffiliationBubble(this.names, {super.key, this.maxShown = 1});

  final List<String> names;

  /// 이름을 몇 개까지 그대로 보이는가. 나머지는 "외 N".
  final int maxShown;

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    final shown = names.take(maxShown).join(' · ');
    final more = names.length - maxShown;
    final label = more > 0 ? '$shown 외 $more' : shown;
    final color = palette.brand;
    final fill = Color.alphaBlend(
      color.withValues(alpha: 0.12),
      palette.surface,
    );
    return Tooltip(
      message: names.join(', '),
      child: CustomPaint(
        painter: _BubblePainter(
          fill: fill,
          border: color.withValues(alpha: 0.3),
        ),
        child: Padding(
          // 아래 꼬리 자리만큼 띄운다.
          padding: const EdgeInsets.fromLTRB(8, 3, 9, 3 + _BubblePainter.tail),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.users, size: 11, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: color, height: 1.2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter({required this.fill, required this.border});

  static const tail = 5.0;
  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTWH(0, 0, size.width, size.height - tail);
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(9))),
      Path()
        ..moveTo(9, body.bottom - 1)
        ..lineTo(7, size.height)
        ..lineTo(16, body.bottom - 1)
        ..close(),
    );
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.fill != fill || old.border != border;
}
