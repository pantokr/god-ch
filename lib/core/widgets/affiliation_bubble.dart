import 'package:flutter/material.dart';

import 'role_chips.dart';

/// 글 · 모임이 어느 소속에 공개되었는지 보이는 작은 소속 표시.
/// 모양은 앱 어디서나 같은 소속 칩([AffiliationChip])이다 (페이지마다 색이나 모양을 바꾸지 않는다).
/// 소속이 여럿이면 "청년부 외 2"처럼 줄이고, 길게 누르면 전체 이름이 보인다. 비어 있으면 아무것도 없다.
class AffiliationBubble extends StatelessWidget {
  const AffiliationBubble(this.names, {super.key, this.maxShown = 1});

  final List<String> names;

  /// 이름을 몇 개까지 그대로 보이는가. 나머지는 "외 N".
  final int maxShown;

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) return const SizedBox.shrink();
    final shown = names.take(maxShown).join(' · ');
    final more = names.length - maxShown;
    return Tooltip(
      message: names.join(', '),
      child: AffiliationChip(
        more > 0 ? '$shown 외 $more' : shown,
        compact: true,
      ),
    );
  }
}
