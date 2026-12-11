import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import '../../../core/icons.dart';
import '../../../core/storage_url.dart';
import '../../../core/theme.dart';
import '../../../data/models/notice.dart';

/// 공지 본문: 글과 이미지를 순서대로 잇는다. 이미지를 누르면 [onImageTap]이 그 주소로 불린다.
class NoticeBody extends StatelessWidget {
  const NoticeBody({super.key, required this.blocks, this.onImageTap});

  final List<NoticeBlock> blocks;
  final ValueChanged<String>? onImageTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          if (blocks[i].isImage)
            NoticeImage(
              blocks[i].imageUrl!,
              onTap: onImageTap == null
                  ? null
                  : () => onImageTap!(blocks[i].imageUrl!),
            )
          else
            SelectableText(
              blocks[i].text!,
              style: const TextStyle(fontSize: 15, height: 1.6),
            ),
        ],
      ],
    );
  }
}

/// 공지 본문의 이미지: 비율을 그대로 두고 폭에 맞춘다. 이 앱 Storage의 이미지만 불러온다.
/// [onTap]이 있으면 눌러서 크게 넘겨 본다.
class NoticeImage extends StatelessWidget {
  const NoticeImage(this.url, {super.key, this.onTap});

  final String url;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final placeholder = Container(
      height: 180,
      color: palette.brand.withValues(alpha: 0.08),
      alignment: Alignment.center,
      child: Icon(AppIcons.image, color: palette.brand.withValues(alpha: 0.5)),
    );
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: !isStorageUrl(url)
          ? placeholder
          : Image.network(
              url,
              fit: BoxFit.fitWidth,
              width: double.infinity,
              errorBuilder: (_, _, _) => placeholder,
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : placeholder,
            ),
    );
    if (onTap == null) return image;
    return MouseRegion(
      cursor: SystemMouseCursors.zoomIn,
      child: GestureDetector(onTap: onTap, child: image),
    );
  }
}

/// 공지 이미지를 화면 가득 넘겨 본다: 좌우로 밀거나 화살표 · 키보드로 넘기고, 두 손가락 · 휠로 키운다.
Future<void> showNoticeImages(
  BuildContext context, {
  required List<String> urls,
  int initial = 0,
}) {
  final list = [
    for (final u in urls)
      if (isStorageUrl(u)) u,
  ];
  if (list.isEmpty) return Future.value();
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      barrierDismissible: true,
      pageBuilder: (_, _, _) =>
          _ImageViewer(urls: list, initial: initial.clamp(0, list.length - 1)),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );
}

class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.urls, required this.initial});

  final List<String> urls;
  final int initial;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  late final _controller = PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i < 0 || i >= widget.urls.length) return;
    _controller.animateToPage(
      i,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _round(IconData icon, String tip, VoidCallback? onTap) => Material(
    color: Colors.white.withValues(alpha: onTap == null ? 0.06 : 0.14),
    shape: const CircleBorder(),
    child: IconButton(
      tooltip: tip,
      onPressed: onTap,
      icon: Icon(
        icon,
        color: Colors.white.withValues(alpha: onTap == null ? 0.3 : 1),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final n = widget.urls.length;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _go(_page - 1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _go(_page + 1),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: Stack(
              children: [
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                    },
                  ),
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: n,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) => InteractiveViewer(
                      maxScale: 4,
                      child: Center(
                        child: Image.network(
                          widget.urls[i],
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Icon(
                            AppIcons.image,
                            size: 48,
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 위쪽: 몇 번째인지와 닫기.
                Positioned(
                  left: 16,
                  right: 8,
                  top: 8,
                  child: Row(
                    children: [
                      if (n > 1)
                        Text(
                          '${_page + 1} / $n',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                      const Spacer(),
                      _round(
                        AppIcons.x,
                        '닫기',
                        () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
                // 넓은 화면은 좌우 화살표로도 넘긴다.
                if (wide && n > 1) ...[
                  Positioned(
                    left: 12,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _round(
                        AppIcons.caretLeft,
                        '이전',
                        _page > 0 ? () => _go(_page - 1) : null,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _round(
                        AppIcons.caretRight,
                        '다음',
                        _page < n - 1 ? () => _go(_page + 1) : null,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
