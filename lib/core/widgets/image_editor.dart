import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../icons.dart';
import '../image_edit.dart';
import '../theme.dart';
import 'app_loader.dart';

export '../image_edit.dart' show EditedImage;

/// 이미지 파일을 고른 뒤 편집 화면을 거쳐 돌려준다. 고르기나 편집을 취소하면 null.
/// 앱에서 이미지를 올리는 곳은 모두 이 함수(또는 [editImage])를 거친다.
///
/// [aspectRatio]를 주면 자르는 영역이 그 가로:세로 비로 고정된다 (게시되는 모양과 같게).
/// [circle]이면 원형 썸네일처럼 보일 자리를 원으로 안내한다.
/// [resizable]이 false면 크기 고르기를 숨긴다 (올리는 쪽이 크기를 정하는 썸네일 등).
Future<EditedImage?> pickAndEditImage(
  BuildContext context, {
  double? aspectRatio,
  bool circle = false,
  bool resizable = true,
  String title = '이미지 편집',
}) async {
  final file = await FilePicker.pickFile(type: FileType.image);
  if (file == null || !context.mounted) return null;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return null;
  return editImage(
    context,
    fileName: file.name,
    bytes: bytes,
    aspectRatio: aspectRatio,
    circle: circle,
    resizable: resizable,
    title: title,
  );
}

/// 이미 가진 이미지([bytes])를 편집 화면에서 고치게 한다. 취소하면 null.
Future<EditedImage?> editImage(
  BuildContext context, {
  required String fileName,
  required Uint8List bytes,
  double? aspectRatio,
  bool circle = false,
  bool resizable = true,
  String title = '이미지 편집',
}) => Navigator.of(context, rootNavigator: true).push<EditedImage>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ImageEditorPage(
      fileName: fileName,
      bytes: bytes,
      aspectRatio: aspectRatio,
      circle: circle,
      resizable: resizable,
      title: title,
    ),
  ),
);

/// 이미지 간단 편집 화면: 자르기(영역), 회전, 반전, 크기.
/// 완료하면 [EditedImage]를, 닫으면 null을 돌려준다.
class ImageEditorPage extends StatefulWidget {
  const ImageEditorPage({
    super.key,
    required this.fileName,
    required this.bytes,
    this.aspectRatio,
    this.circle = false,
    this.resizable = true,
    this.title = '이미지 편집',
  });

  final String fileName;
  final Uint8List bytes;
  final double? aspectRatio;
  final bool circle;
  final bool resizable;
  final String title;

  /// 크기 고르기의 긴 변 길이(px). null은 원본 크기.
  static const sizeOptions = <int?>[null, 2048, 1280, 800];

  /// 비율 고르기 (비율이 고정되지 않은 경우). null은 자유.
  static const ratioOptions = <(String, double?)>[
    ('자유', null),
    ('1:1', 1),
    ('4:3', 4 / 3),
    ('3:4', 3 / 4),
    ('16:9', 16 / 9),
  ];

  @override
  State<ImageEditorPage> createState() => _ImageEditorPageState();
}

class _ImageEditorPageState extends State<ImageEditorPage> {
  ui.Image? _image;
  bool _failed = false;
  bool _saving = false;

  int _turns = 0;
  bool _flipX = false;
  bool _flipY = false;

  /// 자를 영역. 회전 · 반전한 뒤 화면에 보이는 이미지 기준 0~1 비율.
  Rect _crop = const Rect.fromLTRB(0, 0, 1, 1);
  late double? _ratio = widget.aspectRatio;
  int? _maxSide;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _image = frame.image;
        _resetCrop();
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  /// 회전을 반영한 이미지의 가로 · 세로(px).
  Size get _shownSize {
    final im = _image!;
    return _turns.isOdd
        ? Size(im.height.toDouble(), im.width.toDouble())
        : Size(im.width.toDouble(), im.height.toDouble());
  }

  /// 비율이 있으면 그 비율로 가장 크게, 없으면 전체를 고른다 (가운데 기준).
  void _resetCrop() {
    final r = _ratio;
    if (r == null) {
      _crop = const Rect.fromLTRB(0, 0, 1, 1);
      return;
    }
    final s = _shownSize;
    var w = s.width, h = w / r;
    if (h > s.height) {
      h = s.height;
      w = h * r;
    }
    final nw = w / s.width, nh = h / s.height;
    _crop = Rect.fromLTWH((1 - nw) / 2, (1 - nh) / 2, nw, nh);
  }

  /// 화면 기준 시계(또는 반시계) 방향으로 돌린다.
  void _rotate(bool clockwise) {
    setState(() {
      // 한쪽으로만 뒤집혀 있으면 원본 기준 회전 방향이 화면과 반대다.
      final step = (clockwise ? 1 : -1) * (_flipX != _flipY ? -1 : 1);
      _turns = (_turns + step) % 4;
      if (_ratio != null) {
        _resetCrop();
      } else {
        final c = _crop;
        _crop = clockwise
            ? Rect.fromLTRB(1 - c.bottom, c.left, 1 - c.top, c.right)
            : Rect.fromLTRB(c.top, 1 - c.right, c.bottom, 1 - c.left);
      }
    });
  }

  void _flip(bool horizontal) {
    setState(() {
      final c = _crop;
      if (horizontal) {
        _flipX = !_flipX;
        _crop = Rect.fromLTRB(1 - c.right, c.top, 1 - c.left, c.bottom);
      } else {
        _flipY = !_flipY;
        _crop = Rect.fromLTRB(c.left, 1 - c.bottom, c.right, 1 - c.top);
      }
    });
  }

  void _reset() {
    setState(() {
      _turns = 0;
      _flipX = false;
      _flipY = false;
      _ratio = widget.aspectRatio;
      _maxSide = null;
      _resetCrop();
    });
  }

  /// 결과 이미지의 가로 · 세로(px).
  Size get _resultSize {
    final s = _shownSize;
    var w = s.width * _crop.width, h = s.height * _crop.height;
    final max = _maxSide;
    if (max != null && math.max(w, h) > max) {
      final k = max / math.max(w, h);
      w *= k;
      h *= k;
    }
    return Size(w.roundToDouble(), h.roundToDouble());
  }

  Future<void> _done() async {
    setState(() => _saving = true);
    final edits = ImageEdits(
      quarterTurns: _turns,
      flipX: _flipX,
      flipY: _flipY,
      cropLeft: _crop.left,
      cropTop: _crop.top,
      cropRight: _crop.right,
      cropBottom: _crop.bottom,
      maxSide: _maxSide,
    );
    EditedImage? out;
    try {
      out = await applyImageEdits(widget.fileName, widget.bytes, edits);
    } catch (_) {
      out = null;
    }
    if (!mounted) return;
    if (out == null) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('이미지를 고치지 못했어요.', textAlign: TextAlign.center),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.of(context).pop(out);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ready = _image != null && !_saving;
    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: '닫기',
                    icon: const Icon(AppIcons.x),
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: ready ? _reset : null,
                    child: const Text('초기화'),
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: ready ? _done : null,
                    child: const Text('완료'),
                  ),
                ],
              ),
            ),
            Expanded(child: _preview(context)),
            if (_image != null) _tools(context),
          ],
        ),
      ),
    );
  }

  Widget _preview(BuildContext context) {
    final palette = context.palette;
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'JPG, PNG, GIF, WEBP 이미지만 열 수 있어요.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted),
          ),
        ),
      );
    }
    final image = _image;
    if (image == null || _saving) {
      return const Center(
        child: SizedBox(width: 40, height: 40, child: AppLoader()),
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        const pad = 24.0;
        final avail = Size(
          math.max(1, c.maxWidth - pad * 2),
          math.max(1, c.maxHeight - pad * 2),
        );
        final s = _shownSize;
        final k = math.min(avail.width / s.width, avail.height / s.height);
        final box = Size(s.width * k, s.height * k);
        return Center(
          child: SizedBox.fromSize(
            size: box,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Transform.flip(
                    flipX: _flipX,
                    flipY: _flipY,
                    child: RotatedBox(
                      quarterTurns: _turns,
                      child: RawImage(
                        image: image,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: _CropOverlay(
                    box: box,
                    crop: _crop,
                    ratio: _ratio,
                    circle: widget.circle,
                    // 어두운 바깥 위에 그리므로 테마와 상관없이 흰색이다.
                    color: Colors.white,
                    onChanged: (r) => setState(() => _crop = r),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tools(BuildContext context) {
    final palette = context.palette;
    final result = _resultSize;
    Widget tool(IconData icon, String label, VoidCallback onTap) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: _saving ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: palette.ink, size: 22),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(color: palette.muted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );

    Widget chips<T>(
      List<(String, T)> options,
      T selected,
      ValueChanged<T> onSelect,
    ) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (final (label, value) in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label),
                selected: value == selected,
                onSelected: _saving ? null : (_) => onSelect(value),
              ),
            ),
        ],
      ),
    );

    Widget caption(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Text(text, style: TextStyle(color: palette.muted, fontSize: 12)),
    );

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      padding: const EdgeInsets.only(bottom: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    tool(AppIcons.rotateLeft, '왼쪽 회전', () => _rotate(false)),
                    tool(AppIcons.rotateRight, '오른쪽 회전', () => _rotate(true)),
                    tool(AppIcons.flipHorizontal, '좌우 반전', () => _flip(true)),
                    tool(AppIcons.flipVertical, '상하 반전', () => _flip(false)),
                  ],
                ),
              ),
              if (widget.aspectRatio == null) ...[
                caption('자르기 비율'),
                chips<double?>(ImageEditorPage.ratioOptions, _ratio, (r) {
                  setState(() {
                    _ratio = r;
                    _resetCrop();
                  });
                }),
              ],
              if (widget.resizable) ...[
                caption(
                  '크기 · 결과 ${result.width.toInt()} × ${result.height.toInt()}px',
                ),
                chips<int?>(
                  [
                    for (final s in ImageEditorPage.sizeOptions)
                      (s == null ? '원본' : '최대 ${s}px', s),
                  ],
                  _maxSide,
                  (s) => setState(() => _maxSide = s),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 자를 영역 표시와 조작: 안쪽을 끌면 옮기고, 네 모서리를 끌면 크기를 바꾼다.
class _CropOverlay extends StatefulWidget {
  const _CropOverlay({
    required this.box,
    required this.crop,
    required this.ratio,
    required this.circle,
    required this.color,
    required this.onChanged,
  });

  final Size box;
  final Rect crop;
  final double? ratio;
  final bool circle;
  final Color color;
  final ValueChanged<Rect> onChanged;

  @override
  State<_CropOverlay> createState() => _CropOverlayState();
}

class _CropOverlayState extends State<_CropOverlay> {
  static const _handle = 36.0;
  static const _minSide = 32.0;

  /// 끌기 시작할 때의 영역(px)과 지금까지 끈 거리.
  Rect? _start;
  Offset _moved = Offset.zero;

  Rect get _px => Rect.fromLTRB(
    widget.crop.left * widget.box.width,
    widget.crop.top * widget.box.height,
    widget.crop.right * widget.box.width,
    widget.crop.bottom * widget.box.height,
  );

  void _emit(Rect px) {
    final b = widget.box;
    widget.onChanged(
      Rect.fromLTRB(
        (px.left / b.width).clamp(0.0, 1.0),
        (px.top / b.height).clamp(0.0, 1.0),
        (px.right / b.width).clamp(0.0, 1.0),
        (px.bottom / b.height).clamp(0.0, 1.0),
      ),
    );
  }

  void _begin(DragStartDetails _) {
    _start = _px;
    _moved = Offset.zero;
  }

  void _move(DragUpdateDetails d) {
    final s = _start;
    if (s == null) return;
    _moved += d.delta;
    final b = widget.box;
    final dx = _moved.dx.clamp(-s.left, b.width - s.right).toDouble();
    final dy = _moved.dy.clamp(-s.top, b.height - s.bottom).toDouble();
    _emit(s.shift(Offset(dx, dy)));
  }

  /// [corner]: 0 왼쪽 위, 1 오른쪽 위, 2 오른쪽 아래, 3 왼쪽 아래.
  void _resize(int corner, DragUpdateDetails d) {
    final s = _start;
    if (s == null) return;
    _moved += d.delta;
    final b = widget.box;
    final anchor = [s.bottomRight, s.bottomLeft, s.topLeft, s.topRight][corner];
    final from = [s.topLeft, s.topRight, s.bottomRight, s.bottomLeft][corner];
    final p = from + _moved;
    final sx = (corner == 1 || corner == 2) ? 1.0 : -1.0;
    final sy = corner >= 2 ? 1.0 : -1.0;
    final maxW = sx > 0 ? b.width - anchor.dx : anchor.dx;
    final maxH = sy > 0 ? b.height - anchor.dy : anchor.dy;
    var w = ((p.dx - anchor.dx) * sx).clamp(0.0, maxW).toDouble();
    var h = ((p.dy - anchor.dy) * sy).clamp(0.0, maxH).toDouble();
    final r = widget.ratio;
    if (r != null) {
      // 비율을 지키며 끈 쪽 중 큰 변을 따른다.
      if (h == 0 || w / h > r) {
        h = w / r;
      } else {
        w = h * r;
      }
      if (h < _minSide) {
        h = _minSide;
        w = h * r;
      }
      if (w < _minSide) {
        w = _minSide;
        h = w / r;
      }
      if (w > maxW) {
        w = maxW;
        h = w / r;
      }
      if (h > maxH) {
        h = maxH;
        w = h * r;
      }
    } else {
      w = math.max(w, math.min(_minSide, maxW));
      h = math.max(h, math.min(_minSide, maxH));
    }
    _emit(Rect.fromPoints(anchor, anchor + Offset(sx * w, sy * h)));
  }

  void _end([DragEndDetails? _]) => _start = null;

  @override
  Widget build(BuildContext context) {
    final r = _px;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _CropPainter(r, widget.circle, widget.color),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: r,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: _begin,
            onPanUpdate: _move,
            onPanEnd: _end,
            child: const MouseRegion(cursor: SystemMouseCursors.move),
          ),
        ),
        for (var i = 0; i < 4; i++)
          Positioned(
            left: ([r.left, r.right, r.right, r.left][i]) - _handle / 2,
            top: ([r.top, r.top, r.bottom, r.bottom][i]) - _handle / 2,
            width: _handle,
            height: _handle,
            child: MouseRegion(
              cursor: i.isEven
                  ? SystemMouseCursors.resizeUpLeftDownRight
                  : SystemMouseCursors.resizeUpRightDownLeft,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: _begin,
                onPanUpdate: (d) => _resize(i, d),
                onPanEnd: _end,
                child: Center(
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: widget.color,
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(color: Colors.black38, blurRadius: 3),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 자를 영역 바깥을 어둡게 하고, 영역에 테두리와 3등분 안내선을 그린다.
/// [circle](아바타)이면 실제 화면처럼 원 안만 밝게 두고 원 밖(사각형의 네 귀퉁이 포함)은 어둡게 한다:
/// 원 안이 그대로 아바타에 보이는 부분이다.
class _CropPainter extends CustomPainter {
  _CropPainter(this.rect, this.circle, this.color);

  final Rect rect;
  final bool circle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = Path();
    if (circle) {
      shape.addOval(rect);
    } else {
      shape.addRect(rect);
    }
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(shape, Offset.zero);
    canvas.drawPath(
      outside,
      Paint()..color = Colors.black.withValues(alpha: circle ? 0.62 : 0.54),
    );

    // 3등분 안내선은 보이는 자리(원 · 사각형) 안에만.
    canvas.save();
    canvas.clipPath(shape);
    final line = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = rect.left + rect.width * i / 3;
      final y = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), line);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), line);
    }
    canvas.restore();

    final border = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (circle) {
      // 원형 아바타 테두리. 모서리 손잡이가 붙는 사각형은 아주 옅게만.
      canvas.drawOval(rect, border);
      canvas.drawRect(
        rect,
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    } else {
      canvas.drawRect(rect, border);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.rect != rect || old.circle != circle || old.color != color;
}
