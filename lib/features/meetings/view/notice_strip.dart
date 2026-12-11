import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/widgets/stat_icons.dart' show Pastel;
import '../../../data/models/meeting_settings.dart';
import '../../../data/models/member.dart';
import '../../../data/models/notice.dart';
import '../../home/view/content_widgets.dart';
import '../view_model/notice_view_models.dart';
import '../../../core/widgets/pressable.dart';
import '../../../core/image_ratio.dart';

/// 홈 맨 위 히어로에 싣는 공지를 받아 [builder]에 넘긴다.
/// 받기 전에는 null, 모임 일정 설정에서 공지 표시를 껐거나 게시된 공지가 없으면 빈 목록이다.
class NoticeFeed extends StatelessWidget {
  const NoticeFeed({super.key, required this.me, required this.builder});

  final Member me;
  final Widget Function(BuildContext context, List<Notice>? notices) builder;

  /// 히어로에 싣는 공지 수.
  static const shown = 5;

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder<NoticeListViewModel>(
      key: ValueKey('notice-feed/${me.churchId}'),
      create: (context) =>
          NoticeListViewModel(AppScope.read(context).meetings, me.churchId),
      builder: (context, vm) => StreamBuilder<MeetingSettings>(
        stream: vm.settings,
        builder: (context, settings) {
          final s = settings.data;
          if (s == null) return builder(context, null);
          if (!s.showNotices) return builder(context, const []);
          return StreamBuilder<List<Notice>>(
            stream: vm.visible,
            builder: (context, snap) =>
                builder(context, snap.data?.take(shown).toList()),
          );
        },
      ),
    );
  }
}

/// 홈 히어로: 공지를 폭 전체로 넘겨 보는 이미지 띠. 손가락 · 마우스로 밀거나 5초마다 저절로 넘어간다.
/// 이미지 위에 공지 알약 · 올린 때 · 제목을 흰 글자로 얹는다. 아래 [overlap]만큼은 위로 올라오는 홈 내용이 덮으므로
/// 글과 점은 그 위에 둔다. [radius]는 넓은 화면에서 띠의 모서리 (폰은 화면 끝까지 차서 0).
class NoticeHero extends StatefulWidget {
  const NoticeHero({
    super.key,
    required this.notices,
    required this.churchId,
    this.overlap = 0,
    this.radius = 0,
  });

  final List<Notice> notices;
  final String churchId;
  final double overlap;
  final double radius;

  /// 폰 히어로의 가로:세로 비 (앱의 썸네일 비율).
  static const phoneRatio = ImageRatio.cover;

  /// 넓은 화면 히어로의 가로:세로 비 (폭 전체 썸네일 비율은 너무 높다).
  static const wideRatio = 2.4;

  /// 이 폭부터는 낮고 긴 띠로 보인다.
  static const wideFrom = 600.0;

  /// 폭이 [width]일 때 히어로 높이 (화면 높이의 0.6을 넘지 않는다).
  static double heightFor(BuildContext context, double width) {
    final h = width / (width >= wideFrom ? wideRatio : phoneRatio);
    final cap = MediaQuery.sizeOf(context).height * 0.6;
    return h > cap ? cap : h;
  }

  @override
  State<NoticeHero> createState() => _NoticeHeroState();
}

class _NoticeHeroState extends State<NoticeHero> {
  /// 저절로 넘어가는 간격.
  static const _interval = Duration(seconds: 5);

  late final PageController _controller = PageController();
  int _page = 0;
  Timer? _timer;

  int get _count => widget.notices.length;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant NoticeHero old) {
    super.didUpdateWidget(old);
    if (_page >= _count) _page = 0;
    _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// 넘기고 나면 처음부터 다시 센다 (손으로 넘긴 직후에 바로 넘어가지 않게).
  void _restartTimer() {
    _timer?.cancel();
    if (_count < 2) return;
    _timer = Timer.periodic(_interval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = _page + 1 >= _count ? 0 : _page + 1;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _goTo(int i) => _controller.animateToPage(
    i,
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= NoticeHero.wideFrom;
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 웹에서는 마우스로도 끌어 넘긴다.
              ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.stylus,
                  },
                ),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _count,
                  onPageChanged: (i) {
                    setState(() => _page = i);
                    _restartTimer();
                  },
                  itemBuilder: (context, i) => _NoticeSlide(
                    notice: widget.notices[i],
                    churchId: widget.churchId,
                    wide: wide,
                    bottom: widget.overlap,
                  ),
                ),
              ),
              if (_count > 1)
                Positioned(
                  right: wide ? 24 : 16,
                  bottom: widget.overlap + (wide ? 26 : 18),
                  child: _HeroDots(count: _count, page: _page, onTap: _goTo),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 히어로 위의 흰 점: 지금 장은 길게.
class _HeroDots extends StatelessWidget {
  const _HeroDots({required this.count, required this.page, this.onTap});

  final int count;
  final int page;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap == null ? null : () => onTap!(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                width: i == page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: Colors.white.withValues(alpha: i == page ? 0.95 : 0.5),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 히어로 한 장: 이미지(없으면 파스텔 면에 확성기) 위에 어두워지는 막과 흰 글자.
/// 폰은 아래쪽, 넓은 화면은 왼쪽에 글을 둔다 (넓은 화면은 본문 앞부분도). [bottom]은 덮이는 높이.
class _NoticeSlide extends StatelessWidget {
  const _NoticeSlide({
    required this.notice,
    required this.churchId,
    required this.wide,
    required this.bottom,
  });

  final Notice notice;
  final String churchId;
  final bool wide;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final n = notice;
    final hue = Pastel.hue(Pastel.indexOf(n.id));
    final cover = n.coverUrl;
    const white = Colors.white;

    return Pressable(
      onTap: () => context.push(Routes.notice(churchId, n.id)),
      lift: 0,
      builder: (context, hovered) => Stack(
        fit: StackFit.expand,
        children: [
          // 모임 카드와 같은 파스텔 면 (이미지가 없거나 불러오는 동안).
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [hue, Color.lerp(hue, Colors.black, 0.3)!],
              ),
            ),
          ),
          AnimatedScale(
            scale: hovered ? 1.03 : 1,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            child: cover.isNotEmpty
                ? ContentImage(cover)
                : Align(
                    alignment: const Alignment(0.75, -0.4),
                    child: Icon(
                      AppIcons.megaphone,
                      size: 72,
                      color: white.withValues(alpha: 0.85),
                    ),
                  ),
          ),
          // 어두워지는 막: 흰 글자가 어떤 사진 위에서도 읽히게.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: wide ? Alignment.centerLeft : Alignment.topCenter,
                end: wide ? Alignment.centerRight : Alignment.bottomCenter,
                stops: const [0, 0.55, 1],
                colors: wide
                    ? const [
                        Color(0xB4000000),
                        Color(0x3C000000),
                        Color(0x00000000),
                      ]
                    : const [
                        Color(0x00000000),
                        Color(0x30000000),
                        Color(0xD2000000),
                      ],
              ),
            ),
          ),
          Positioned(
            left: wide ? 32 : 20,
            right: wide ? null : 20,
            width: wide ? 400 : null,
            top: wide ? 28 : null,
            bottom: bottom + (wide ? 28 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    // 사진 위의 잔잔한 반투명 흰 알약.
                    Container(
                      padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
                      decoration: BoxDecoration(
                        color: white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(AppIcons.megaphone, size: 12, color: white),
                          SizedBox(width: 4),
                          Text(
                            '공지',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.2,
                              color: white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        fmtPosted(n.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: white.withValues(alpha: 0.8),
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  n.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: wide ? 26 : 22,
                    height: 1.28,
                    letterSpacing: -0.6,
                    color: white,
                    shadows: const [
                      Shadow(color: Color(0x66000000), blurRadius: 8),
                    ],
                  ),
                ),
                if (wide && n.plainText.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Flexible(
                    child: Text(
                      n.plainText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: white.withValues(alpha: 0.82),
                        fontSize: 14,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
