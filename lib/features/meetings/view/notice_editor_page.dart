import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../core/icons.dart';
import '../../../core/layout/discard_guard.dart';
import '../../../core/layout/sub_page.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/char_counter.dart';
import '../../../core/widgets/image_editor.dart';
import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/thumbnail_field.dart';
import 'meeting_format.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/member.dart';
import '../../../data/models/notice.dart';
import '../../church/view/member_gate.dart';
import '../data/notice_repository.dart';
import '../view_model/notice_view_models.dart';
import 'notice_detail_page.dart';
import 'notice_widgets.dart';

/// 주소 `/churches/:cid/notice/new`: 새 공지 쓰기.
class NoticeCreateRoute extends StatelessWidget {
  const NoticeCreateRoute({super.key, required this.churchId});

  final String churchId;

  @override
  Widget build(BuildContext context) => MemberGate(
    churchId: churchId,
    builder: (context, me) => NoticeEditorPage(me: me),
  );
}

/// 주소 `/churches/:cid/notice/:id`: 공지 보기.
class NoticeDetailRoute extends StatelessWidget {
  const NoticeDetailRoute({
    super.key,
    required this.churchId,
    required this.id,
  });

  final String churchId;
  final String id;

  @override
  Widget build(BuildContext context) => MemberGate(
    churchId: churchId,
    builder: (context, me) => NoticeDetailPage(me: me, id: id),
  );
}

/// 주소 `/churches/:cid/notice/:id/edit`: 공지 수정. 공지는 주소의 ID로 불러온다.
class NoticeEditRoute extends StatelessWidget {
  const NoticeEditRoute({super.key, required this.churchId, required this.id});

  final String churchId;
  final String id;

  @override
  Widget build(BuildContext context) => MemberGate(
    churchId: churchId,
    builder: (context, me) => FutureBuilder<Notice?>(
      future: AppScope.read(context).meetings.notices.load(churchId, id),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: AppLoader()));
        }
        final n = snap.data;
        if (n == null) {
          return SubPage(
            title: '',
            barTitle: '공지 수정',
            fallbackLocation: Routes.section(churchId, ChurchSection.notices),
            child: const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: Text('삭제된 공지')),
            ),
          );
        }
        return NoticeEditorPage(me: me, notice: n);
      },
    ),
  );
}

/// 작성 중인 본문 한 덩어리: 글(입력칸) 또는 이미지.
/// 편집 중에는 늘 글 · 이미지 · 글 · 이미지 · 글처럼 이미지 앞뒤에 글 칸이 있다 (비어 있을 수 있다).
class _Block {
  _Block.text(String text)
    : text = TextEditingController(text: text),
      focus = FocusNode(),
      url = null;
  _Block.image(String this.url) : text = null, focus = null;

  final TextEditingController? text;
  final FocusNode? focus;
  final String? url;

  bool get isImage => url != null;

  NoticeBlock get value =>
      isImage ? NoticeBlock.image(url!) : NoticeBlock.text(text!.text);

  void dispose() {
    text?.dispose();
    focus?.dispose();
  }
}

/// 공지 작성 · 수정 ([notice]가 있으면 수정). 본문에는 글 사이사이에 이미지를 넣을 수 있다:
/// 이미지 넣기를 누르면 마지막으로 쓰던 글 칸의 커서 자리에 이미지가 들어간다.
class NoticeEditorPage extends StatefulWidget {
  const NoticeEditorPage({super.key, required this.me, this.notice});

  final Member me;
  final Notice? notice;

  @override
  State<NoticeEditorPage> createState() => _NoticeEditorPageState();
}

class _NoticeEditorPageState extends State<NoticeEditorPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.notice?.title);
  late final _image = TextEditingController(text: widget.notice?.imageUrl);
  late final List<_Block> _blocks = _initialBlocks();

  /// 이미지를 넣을 글 칸 (마지막으로 커서가 있던 칸).
  int _cursorBlock = 0;

  /// 본문이 바뀔 때 다시 그리도록 알린다 (저장 확인 판단).
  final _changes = ValueNotifier(0);

  List<_Block> _initialBlocks() {
    final out = <_Block>[];
    for (final b in widget.notice?.blocks ?? const <NoticeBlock>[]) {
      if (b.isImage) {
        if (out.isEmpty || out.last.isImage) out.add(_watch(_Block.text('')));
        out.add(_Block.image(b.imageUrl!));
      } else if (out.isNotEmpty && !out.last.isImage) {
        out.last.text!.text = '${out.last.text!.text}\n${b.text}';
      } else {
        out.add(_watch(_Block.text(b.text!)));
      }
    }
    if (out.isEmpty || out.last.isImage) out.add(_watch(_Block.text('')));
    return out;
  }

  /// 글 칸에 커서가 들어오면 그 칸을 이미지 넣을 자리로 기억한다.
  _Block _watch(_Block b) {
    b.focus!.addListener(() {
      if (b.focus!.hasFocus) _cursorBlock = _blocks.indexOf(b);
    });
    b.text!.addListener(_touch);
    return b;
  }

  void _touch() => _changes.value++;

  @override
  void dispose() {
    _title.dispose();
    _image.dispose();
    for (final b in _blocks) {
      b.dispose();
    }
    _changes.dispose();
    super.dispose();
  }

  List<NoticeBlock> get _current => [for (final b in _blocks) b.value];

  bool get _dirty {
    final before = widget.notice;
    if (_title.text.trim() != (before?.title ?? '').trim()) return true;
    if (_image.text != (before?.imageUrl ?? '')) return true;
    final now = normalizeNoticeBlocks(_current);
    final was = normalizeNoticeBlocks(before?.blocks ?? const []);
    if (now.length != was.length) return true;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != was[i]) return true;
    }
    return false;
  }

  int get _imageCount => _blocks.where((b) => b.isImage).length;

  String get _fallback =>
      Routes.section(widget.me.churchId, ChurchSection.notices);

  void _leave(GoRouter router) =>
      router.canPop() ? router.pop() : router.go(_fallback);

  Future<void> _cancel() async {
    final router = GoRouter.of(context);
    if (!_dirty || await confirmDiscard(context)) _leave(router);
  }

  /// 이미지를 골라 올리고, 마지막으로 쓰던 글 칸의 커서 자리에 넣는다 (커서 뒤의 글은 이미지 아래로 내려간다).
  Future<void> _insertImage(NoticeEditorViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    if (_imageCount >= Notice.maxImages) {
      showToastOn(messenger, '이미지는 ${Notice.maxImages}장까지 넣을 수 있어요.');
      return;
    }
    // 고른 이미지는 편집 화면(자르기 등)을 거친다. 취소하면 null.
    final file = await pickAndEditImage(context);
    if (file == null) return;
    final url = await vm.uploadImage(file.bytes);
    if (!mounted) return;
    if (url == null) {
      showToastOn(messenger, vm.error ?? '이미지를 올리지 못했어요.');
      return;
    }
    setState(() {
      final i = _cursorBlock.clamp(0, _blocks.length - 1);
      final at = _blocks[i].isImage ? _blocks.length - 1 : i;
      final ctrl = _blocks[at].text!;
      final sel = ctrl.selection;
      final offset = sel.isValid
          ? sel.start.clamp(0, ctrl.text.length)
          : ctrl.text.length;
      final before = ctrl.text.substring(0, offset);
      final after = ctrl.text.substring(offset);
      ctrl.text = before.replaceAll(RegExp(r'\n+$'), '');
      final next = _watch(_Block.text(after.replaceAll(RegExp(r'^\n+'), '')));
      _blocks.insertAll(at + 1, [_Block.image(url), next]);
      _cursorBlock = at + 2;
    });
    _touch();
  }

  /// 이미지를 빼고, 앞뒤 글 칸을 하나로 합친다.
  void _removeImage(int index) {
    setState(() {
      final prev = _blocks[index - 1];
      final next = _blocks[index + 1];
      final a = prev.text!.text;
      final b = next.text!.text;
      prev.text!.text = a.isEmpty
          ? b
          : b.isEmpty
          ? a
          : '$a\n$b';
      _blocks.removeRange(index, index + 2);
      next.dispose();
      _cursorBlock = index - 1;
    });
    _touch();
  }

  Future<void> _save(NoticeEditorViewModel vm) async {
    if (!_form.currentState!.validate()) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await vm.save(
      title: _title.text,
      blocks: _current,
      imageUrl: _image.text,
    );
    if (ok) {
      _leave(router);
      if (!vm.isEditing) showToastOn(messenger, '추가되었습니다');
    } else {
      showToastOn(messenger, '저장하지 못했습니다: ${vm.error}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ViewModelBuilder<NoticeEditorViewModel>(
      create: (context) => NoticeEditorViewModel(
        AppScope.read(context).meetings,
        widget.me,
        existing: widget.notice,
      ),
      builder: (context, vm) => DiscardGuard(
        isDirty: () => _dirty,
        listenable: Listenable.merge([_title, _image, _changes]),
        onDiscard: () => _leave(GoRouter.of(context)),
        child: SubPage(
          onBack: _cancel,
          title: '',
          barTitle: vm.isEditing ? '공지 수정' : '공지 작성',
          fallbackLocation: _fallback,
          child: !vm.canWrite
              ? const Card(
                  child: Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: Text('작성 권한이 없습니다')),
                  ),
                )
              : Form(
                  key: _form,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 모임 만들기와 같은 순서: 썸네일 · 제목 · 내용.
                          ThumbnailField(
                            controller: _image,
                            name: _title.text,
                            upload: (_, bytes) =>
                                vm.uploadImage(bytes, cover: true),
                            label: '썸네일',
                            aspectRatio: meetingThumbRatio,
                          ),
                          const SizedBox(height: 20),
                          LabeledField(
                            label: '제목',
                            stacked: true,
                            child: TextFormField(
                              controller: _title,
                              maxLength: Notice.maxTitle,
                              buildCounter: charCounter,
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? '제목을 입력해 주세요'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(left: 2),
                                child: Text(
                                  '내용',
                                  style: TextStyle(fontSize: 14),
                                ),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: vm.uploading || vm.busy
                                    ? null
                                    : () => _insertImage(vm),
                                icon: vm.uploading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(AppIcons.image, size: 18),
                                label: const Text('이미지 넣기'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          _BodyEditor(
                            blocks: _blocks,
                            onRemoveImage: _removeImage,
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: vm.busy ? null : _cancel,
                                child: const Text('취소'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: vm.busy || vm.uploading
                                    ? null
                                    : () => _save(vm),
                                child: const Text('저장'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// 본문 편집 칸: 테두리 하나 안에 글 칸과 이미지가 차례로 놓인다.
class _BodyEditor extends StatelessWidget {
  const _BodyEditor({required this.blocks, required this.onRemoveImage});

  final List<_Block> blocks;
  final ValueChanged<int> onRemoveImage;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 240),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < blocks.length; i++)
            if (blocks[i].isImage)
              Padding(
                key: ObjectKey(blocks[i]),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Stack(
                  children: [
                    NoticeImage(blocks[i].url!),
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: '이미지 빼기',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            AppIcons.x,
                            size: 18,
                            color: Colors.white,
                          ),
                          onPressed: () => onRemoveImage(i),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              TextField(
                key: ObjectKey(blocks[i]),
                controller: blocks[i].text,
                focusNode: blocks[i].focus,
                maxLength: Notice.maxText,
                buildCounter: (
                  _, {
                  required currentLength,
                  required isFocused,
                  maxLength,
                }) => null,
                keyboardType: TextInputType.multiline,
                maxLines: null,
                minLines: blocks.length == 1 ? 8 : 1,
                style: const TextStyle(fontSize: 15, height: 1.6),
                decoration: InputDecoration.collapsed(
                  hintText: i == 0 ? '내용' : '',
                ),
              ),
        ],
      ),
    );
  }
}
