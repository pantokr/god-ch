import 'package:flutter/material.dart';

import '../../../core/layout/discard_guard.dart';
import '../../../core/icons.dart';
import '../../../core/layout/sub_page.dart';
import '../../../core/widgets/trash_icon.dart';

import '../../../core/widgets/char_counter.dart';
import '../../../core/widgets/choice_row.dart';

import '../../../core/widgets/labeled_field.dart';

import '../../../app/app_scope.dart';
import '../../../core/layout/app_dialog.dart';
import '../../../data/models/devotion_settings.dart';
import '../../../data/models/church_content.dart';
import 'bible_picker_dialog.dart';

/// 말씀묵상 작성 · 수정에서 입력한 값. 첫 말씀 · 묵상은 [title] · [body] · [meditation]에, 둘째부터는 [extras]에 있다.
class DevotionFormResult {
  const DevotionFormResult(
    this.title,
    this.body,
    this.meditation,
    this.date, {
    this.extras = const [],
    this.authorHidden = false,
  });

  final String title;
  final String body;
  final String meditation;
  final List<DevotionPassage> extras;
  final DateTime date;

  /// 작성자 비공개: 본인과 교역자 이상만 글쓴이를 본다 (교회가 허용했을 때만).
  final bool authorHidden;
}

/// 말씀묵상 작성 · 수정 화면. 중보기도 쓰기와 같은 모양의 페이지(뒤로가기 + 카드 안의 폼)다. 취소하면 null.
/// [heading]은 맨 위의 모임 · 그날 읽기 표시, [initialVerse]는 첫 구절 고르기를 여는 자리다.
Future<DevotionFormResult?> showDevotionForm(
  BuildContext context, {
  required String churchId,
  ChurchContent? initial,
  String heading = '',
  String initialVerse = '',
  // 중보기도 쓰기와 같이 상단 탭이 없는 전체 화면으로 연다 (가장 바깥 Navigator).
}) => Navigator.of(context, rootNavigator: true).push<DevotionFormResult>(
  MaterialPageRoute(
    builder: (_) => Builder(
      builder: (context) => SubPage(
        title: '',
        barTitle: initial == null ? '말씀묵상 작성' : '말씀묵상 수정',
        fallbackLocation: '',
        onBack: () => Navigator.of(context).maybePop(),
        child: _Form(
          churchId: churchId,
          initial: initial,
          heading: heading,
          initialVerse: initialVerse,
        ),
      ),
    ),
  ),
);

class _Form extends StatefulWidget {
  const _Form({
    required this.churchId,
    this.initial,
    this.heading = '',
    this.initialVerse = '',
  });

  final String churchId;
  final ChurchContent? initial;
  final String heading;
  final String initialVerse;

  @override
  State<_Form> createState() => _FormState();
}

/// 작성 중인 말씀 · 묵상 한 벌: 불러온 구절과 본문, 묵상 입력칸.
class _Passage {
  _Passage({String verse = '', this.verseText = '', String meditation = ''})
    : verse = verse,
      verseField = TextEditingController(text: verse),
      meditation = TextEditingController(text: meditation);

  String verse;
  String verseText;
  final TextEditingController verseField;
  final TextEditingController meditation;

  /// 묵상만 채우면 된다: 성경 인용은 기본이지만 없이 써도 된다.
  bool get complete =>
      meditation.text.trim().length >= ChurchContent.minMeditation;

  DevotionPassage toPassage() => DevotionPassage(
    title: verse,
    body: verseText,
    meditation: meditation.text,
  );

  void dispose() {
    verseField.dispose();
    meditation.dispose();
  }
}

class _FormState extends State<_Form> {
  // 구절과 말씀은 직접 쓰지 않고 성경에서 불러온다. 한 글에 말씀 · 묵상을 최대 10벌까지 담는다.
  late final List<_Passage> _passages = [
    for (final p in widget.initial?.passages ?? const <DevotionPassage>[])
      _Passage(verse: p.title, verseText: p.body, meditation: p.meditation),
    if (widget.initial == null) _Passage(),
  ];
  late final DateTime _date = widget.initial?.date ?? DateTime.now();
  late bool _authorHidden = widget.initial?.authorHidden ?? false;

  @override
  void dispose() {
    for (final p in _passages) {
      p.dispose();
    }
    super.dispose();
  }

  /// 성경 구절을 골라 불러온다: 구절 이름과 본문이 함께 들어온다.
  Future<void> _pickVerse(_Passage p) async {
    final pick = await showAppDialog<BiblePick>(
      context,
      // 이미 불러온 구절이 있으면(수정) 불러오기를 누르자마자 그 구절이 골라져 있다.
      child: BiblePickerDialog(
        initialTitle: p.verse.isEmpty ? widget.initialVerse : p.verse,
      ),
    );
    if (pick == null) return;
    setState(() {
      p.verse = pick.title;
      p.verseField.text = pick.title;
      p.verseText = pick.body;
    });
  }

  /// 불러온 구절을 빼고 성경 인용 없이 쓴다.
  void _clearVerse(_Passage p) => setState(() {
    p.verse = '';
    p.verseField.text = '';
    p.verseText = '';
  });

  /// 불러온 성경 본문을 읽어 본다: 제목 없이 말씀 종이 위에 구절과 본문이 크게 보인다.
  void _viewVerse(_Passage p) => showAppDialog<void>(
    context,
    child: VerseReader(title: p.verse, body: p.verseText),
  );

  void _addPassage() {
    if (_passages.length >= ChurchContent.maxPassages) return;
    setState(() => _passages.add(_Passage()));
  }

  void _removePassage(int i) {
    final p = _passages.removeAt(i);
    setState(() {});
    // 입력칸은 다음 틀에서 내려가므로 한 프레임 뒤에 정리한다.
    WidgetsBinding.instance.addPostFrameCallback((_) => p.dispose());
  }

  bool get _dirty {
    final init = widget.initial?.passages ?? const <DevotionPassage>[];
    if (_passages.length != (init.isEmpty ? 1 : init.length)) return true;
    for (var i = 0; i < _passages.length; i++) {
      final p = _passages[i];
      final o = i < init.length ? init[i] : null;
      if (p.verse != (o?.title ?? '') ||
          p.meditation.text != (o?.meditation ?? '')) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return DiscardGuard(
      isDirty: () => _dirty,
      listenable: Listenable.merge([for (final p in _passages) p.meditation]),
      child: _content(context),
    );
  }

  /// 말씀 · 묵상 한 벌의 카드. 둘째부터는 오른쪽 위에 지우기 버튼이 있다.
  Widget _passageCard(int i) {
    final p = _passages[i];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_passages.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '묵상 ${i + 1}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (i > 0)
                      TextButton.icon(
                        style: TrashIcon.textStyle(context),
                        onPressed: () => _removePassage(i),
                        icon: const TrashIcon(size: 16),
                        label: const Text('삭제'),
                      ),
                  ],
                ),
              ),
            // 한 줄: 불러오기 버튼 + 읽기 전용 입력칸 (불러온 구절이 채워지고, 오른쪽 끝에 읽기 버튼이 붙어 있다).
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Row(
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                    onPressed: () => _pickVerse(p),
                    child: const Text('불러오기'),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: p.verseField,
                      readOnly: true,
                      decoration: InputDecoration(
                        hintText: '인용 없음',
                        // 불러온 구절은 읽어 보거나 빼서 인용 없이 쓸 수 있다.
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: p.verseText.isEmpty
                                  ? null
                                  : () => _viewVerse(p),
                              child: const Text('읽기'),
                            ),
                            if (p.verseText.isNotEmpty)
                              IconButton(
                                tooltip: '인용 빼기',
                                onPressed: () => _clearVerse(p),
                                icon: const Icon(AppIcons.x, size: 16),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            LabeledField(
              label: '묵상',
              stacked: true,
              child: TextField(
                controller: p.meditation,
                minLines: 9,
                maxLines: 24,
                maxLength: 5000,
                buildCounter: charCounter,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: '10자 이상',
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.heading.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(AppIcons.bookOpen, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Text(widget.heading)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < _passages.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _passageCard(i),
        ],
        const SizedBox(height: 12),
        // 한 글에 묵상을 여러 군데 담는다 (최대 10개).
        OutlinedButton.icon(
          onPressed: _passages.length >= ChurchContent.maxPassages
              ? null
              : _addPassage,
          icon: const Icon(AppIcons.plus, size: 18),
          label: Text(
            '묵상 추가 (${_passages.length}/${ChurchContent.maxPassages})',
          ),
        ),
        const SizedBox(height: 12),
        // 작성자 공개 · 저장은 본문 카드와 분리한 카드에 둔다.
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 작성자 공개 여부: 교회가 허용했을 때만 고른다. 비공개 글은 본인과 교역자 이상만 글쓴이를 본다.
                StreamBuilder<DevotionSettings>(
                  stream: AppScope.read(context).contents
                      .settings(widget.churchId),
                  initialData: DevotionSettings.standard,
                  builder: (context, cfg) {
                    final cs = cfg.data ?? DevotionSettings.standard;
                    if (!cs.allowAnonymous || !cs.showAuthor) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: EdgeInsets.zero,
                      child: ChoiceRow<bool>(
                        label: '작성자 공개 여부',
                        roomy: true,
                        options: const [
                          ChoiceOption(false, '공개'),
                          ChoiceOption(true, '비공개'),
                        ],
                        value: _authorHidden,
                        onChanged: (v) => setState(() => _authorHidden = v),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('취소'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed:
                          // 모든 묵상이 채워져 있어야 한다.
                          _passages.any((p) => !p.complete)
                          ? null
                          : () {
                              final first = _passages.first;
                              Navigator.pop(
                                context,
                                DevotionFormResult(
                                  first.verse,
                                  first.verseText,
                                  first.meditation.text,
                                  _date,
                                  extras: [
                                    for (final p in _passages.skip(1))
                                      p.toPassage(),
                                  ],
                                  authorHidden: _authorHidden,
                                ),
                              );
                            },
                      child: const Text('저장'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
