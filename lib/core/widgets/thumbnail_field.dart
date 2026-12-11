import 'app_loader.dart';
import 'trash_icon.dart';
import '../icons.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../layout/app_dialog.dart';
import '../theme.dart';
import '../../features/home/view/content_widgets.dart';
import 'image_editor.dart';
import 'default_avatars.dart';
import 'thumbnail_avatar.dart';
import 'toast.dart';
import '../image_ratio.dart';

/// 썸네일 이미지 입력란. [controller]의 글자가 이미지 주소다 (비어 있으면 이미지가 없는 것).
/// 이미지를 고르면 [upload]로 올리고, 돌려받은 주소를 [controller]에 넣는다.
/// 저장은 이 입력란을 가진 화면의 저장 버튼이 한다.
class ThumbnailField extends StatefulWidget {
  const ThumbnailField({
    super.key,
    required this.controller,
    required this.name,
    required this.upload,
    this.label = '썸네일',
    this.enabled = true,
    this.aspectRatio,
    this.illustrations = false,
  });

  /// 사람의 프로필 사진인가: 기본 일러스트([DefaultAvatars]) 고르기가 있고, 이미지를 지우는 대신 일러스트로 바꾼다.
  final bool illustrations;

  final TextEditingController controller;

  /// 이미지가 없을 때 아이콘에 보여줄 이름의 머리글자.
  final String name;

  /// 이미지를 올리고 주소를 돌려준다. 실패하면 null (오류 문구는 [errorOf]가 아니라 예외로 알린다).
  final Future<String?> Function(String fileName, Uint8List bytes) upload;
  final String label;
  final bool enabled;

  /// 있으면 원 대신 이 가로:세로 비의 사각형으로 미리 보여 준다 (실제로 게시되는 모양과 같게).
  final double? aspectRatio;

  /// 사각형 미리보기의 가로 길이.
  static const previewWidth = 128.0;

  @override
  State<ThumbnailField> createState() => _ThumbnailFieldState();
}

class _ThumbnailFieldState extends State<ThumbnailField> {
  bool _uploading = false;
  String? _error;

  /// 바꾼 뒤 저장해야 반영된다는 것을 토스트로 알린다.
  void _changed() => showToast(context, '저장하면 반영됩니다');

  /// 기본 일러스트 고르기.
  Future<void> _pickIllustration() async {
    final picked = await showAppDialog<int>(
      context,
      maxWidth: 400,
      child: _IllustrationPicker(
        selected: DefaultAvatars.indexOf(widget.controller.text),
      ),
    );
    if (picked == null || !mounted) return;
    final code = DefaultAvatars.code(picked);
    if (code == widget.controller.text) return;
    setState(() {
      widget.controller.text = code;
      _error = null;
    });
    _changed();
  }

  Future<void> _pick() async {
    // 고른 이미지는 편집 화면(자르기 · 회전 · 반전)을 거친다. 게시되는 모양에 맞춰 자른다.
    final file = await pickAndEditImage(
      context,
      aspectRatio: widget.aspectRatio ?? ImageRatio.avatar,
      circle: widget.aspectRatio == null,
      // 썸네일 크기는 올리는 쪽이 정한다.
      resizable: false,
    );
    if (file == null) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final url = await widget.upload(file.fileName, file.bytes);
      if (url == null) {
        _error = '이미지를 올리지 못했어요.';
      } else {
        widget.controller.text = url;
      }
    } catch (e) {
      _error = '$e';
    }
    if (!mounted) return;
    setState(() => _uploading = false);
    if (_error == null) _changed();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final url = widget.controller.text;
    // 일러스트를 고른 상태는 올린 이미지가 아니다 (버튼은 "이미지 선택").
    final hasImage = url.isNotEmpty && DefaultAvatars.indexOf(url) == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(color: palette.muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (widget.aspectRatio == null)
              ThumbnailAvatar(
                name: widget.name,
                url: url,
                radius: 36,
                person: widget.illustrations,
              )
            else
              Container(
                width: ThumbnailField.previewWidth,
                height: ThumbnailField.previewWidth / widget.aspectRatio!,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: palette.border),
                ),
                child: ContentImage(url),
              ),
            const SizedBox(width: 16),
            // 좁은 화면(대화상자)에서도 넘치지 않게 버튼들은 줄바꿈된다.
            Expanded(
              child: _uploading
                  ? const Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: AppLoader(),
                      ),
                    )
                  : widget.enabled
                  ? Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (widget.illustrations)
                          OutlinedButton.icon(
                            onPressed: _pickIllustration,
                            icon: const Icon(AppIcons.smiley, size: 18),
                            label: const Text('기본 일러스트'),
                          ),
                        OutlinedButton.icon(
                          onPressed: _pick,
                          icon: const Icon(AppIcons.image, size: 18),
                          label: Text(hasImage ? '이미지 변경' : '이미지 선택'),
                        ),
                        // 프로필(일러스트)은 늘 일러스트나 이미지 중 하나라 지우지 않는다.
                        if (url.isNotEmpty && !widget.illustrations)
                          TextButton(
                            style: TrashIcon.textStyle(context),
                            onPressed: () {
                              setState(() => widget.controller.clear());
                              _changed();
                            },
                            child: const Text('삭제'),
                          ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}

/// 기본 일러스트 12가지 중 하나를 고르는 창. 고르면 번호를 돌려준다.
class _IllustrationPicker extends StatelessWidget {
  const _IllustrationPicker({this.selected});

  final int? selected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DialogTitle('기본 일러스트'),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (var i = 0; i < DefaultAvatars.count; i++)
              Semantics(
                button: true,
                selected: i == selected,
                label: DefaultAvatars.names[i],
                child: GestureDetector(
                  onTap: () => Navigator.pop(context, i),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == selected
                              ? palette.brand
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: ClipOval(child: DefaultAvatar(index: i)),
                    ),
                  ),
                ),
              ),
          ],
        ),
        DialogActions(
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('닫기'),
            ),
          ],
        ),
      ],
    );
  }
}
