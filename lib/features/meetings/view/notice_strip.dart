import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/stat_icons.dart' show Pastel;
import '../../../data/models/meeting_settings.dart';
import '../../../data/models/member.dart';
import '../../../data/models/notice.dart';
import '../../home/view/content_widgets.dart';
import '../view_model/notice_view_models.dart';
import '../../../core/widgets/glow.dart';
import '../../../core/image_ratio.dart';

/// 모임 일정 화면의 검색 필드 아래 공지사항: 게시된 최신 공지를 넘겨 보는 배너.
/// 모임 일정 격자(알록달록 카드)와 같은 모양이다: 이미지가 중심인 테두리 없는 카드, 이미지 위의 반투명 흰 알약,
/// 아래(넓은 화면은 오른쪽)에 제목과 작은 회색 줄. 한 장이 폭 전체를 차지하고, 손가락 · 마우스로 밀거나 5초마다 저절로 넘어간다.
/// 모임 일정 설정에서 공지 표시를 껐거나 게시된 공지가 없으면 아무것도 그리지 않는다.
class NoticeStrip extends StatelessWidget {
  const NoticeStrip({super.key, required this.me});

  final Member me;

  /// 배너에 싣는 공지 수.
  static const shown = 5;

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder<NoticeListViewModel>(
      key: ValueKey('notice-strip/${me.churchId}'),
      create: (context) =>
          NoticeListViewModel(AppScope.read(context).meetings, me.churchId),
      // 설정을 받기 전에는 그리지 않는다 (꺼 둔 교회에서 잠깐 보였다 사라지지 않게).
      builder: (context, vm) => StreamBuilder<MeetingSettings>(
        stream: vm.settings,
        builder: (context, settings) {
          if (settings.data?.showNotices != true) {
            return const SizedBox.shrink();
          }
          return StreamBuilder<List<Notice>>(
            stream: vm.visible,
            builder: (context, snap) {
              final items = snap.data ?? const <Notice>[];
              if (items.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Gutter(
                  child: _NoticeCarousel(
                    notices: items.take(shown).toList(),
                    churchId: me.churchId,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _NoticeCarousel extends StatefulWidget {
  const _NoticeCarousel({required this.notices, required this.churchId});

  final List<Notice> notices;
  final String churchId;

  @override
  State<_NoticeCarousel> createState() => _NoticeCarouselState();
}

class _NoticeCarouselState extends State<_NoticeCarousel> {
  /// 이미지 영역의 가로:세로 비 (앱의 썸네일 비율).
  static const _imageRatio = ImageRatio.cover;

  /// 넓은 화면에서 이미지가 차지하는 최대 폭 (나머지는 글).
  static const _wideImageMax = 340.0;

  /// 이 폭부터는 이미지를 왼쪽, 글을 오른쪽에 둔다 (전체 폭 이미지는 너무 높아진다).
  static const _wideFrom = 600.0;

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
  void didUpdateWidget(covariant _NoticeCarousel old) {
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
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final wide = width >= _wideFrom;
        // 한 장이 폭 전체를 차지한다.
        // 폰: 폭 전체 이미지 + 아래 글 두 줄. 넓은 화면: 왼쪽 이미지(최대 340) + 오른쪽 글.
        final imageWidth = wide
            ? (width * 0.42).clamp(0.0, _wideImageMax)
            : width;
        final height = wide
            ? imageWidth / _imageRatio
            : width / _imageRatio + 62 * scale;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: height,
              // 웹에서는 마우스로도 끌어 넘긴다.
              child: ScrollConfiguration(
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
                    imageWidth: imageWidth,
                  ),
                ),
              ),
            ),
            if (_count > 1) ...[
              const SizedBox(height: 10),
              GradientDots(count: _count, page: _page, onTap: _goTo),
            ],
          ],
        );
      },
    );
  }
}

/// 배너 한 장 (폭 전체): 이미지(없으면 파스텔 면에 확성기).
/// 폰은 이미지 아래에 제목과 올린 때, 넓은 화면은 이미지 오른쪽에 제목 · 올린 때 · 본문 앞부분.
class _NoticeSlide extends StatelessWidget {
  const _NoticeSlide({
    required this.notice,
    required this.churchId,
    required this.wide,
    required this.imageWidth,
  });

  final Notice notice;
  final String churchId;
  final bool wide;
  final double imageWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final n = notice;
    final hue = Pastel.hue(Pastel.indexOf(n.id));
    final cover = n.coverUrl;
    final soft = palette.muted.withValues(alpha: 0.62);
    final radius = BorderRadius.circular(AppRadius.control);

    final image = AspectRatio(
      aspectRatio: ImageRatio.cover,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 모임 카드와 같은 파스텔 면 (이미지가 없거나 불러오는 동안).
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    hue.withValues(alpha: 0.85),
                    hue.withValues(alpha: 0.45),
                  ],
                ),
              ),
            ),
            if (cover.isNotEmpty)
              ContentImage(cover)
            else
              Align(
                alignment: const Alignment(0.82, 0.2),
                child: Icon(
                  AppIcons.megaphone,
                  size: 64,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
          ],
        ),
      ),
    );

    final title = Text(
      n.title,
      maxLines: wide ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: wide ? 17 : 15,
        height: 1.35,
        fontWeight: FontWeight.w500,
      ),
    );
    final date = Text(
      fmtPosted(n.createdAt),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: soft, fontSize: 12.5, height: 1.3),
    );

    return InkWell(
      onTap: () => context.push(Routes.notice(churchId, n.id)),
      borderRadius: radius,
      child: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: imageWidth, child: image),
                const SizedBox(width: 20),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        const SizedBox(height: 6),
                        date,
                        if (n.plainText.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Flexible(
                            child: Text(
                              n.plainText,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.ink.withValues(alpha: 0.75),
                                fontSize: 14,
                                height: 1.55,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                image,
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [title, const SizedBox(height: 4), date],
                  ),
                ),
              ],
            ),
    );
  }
}
