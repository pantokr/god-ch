import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/layout/app_dialog.dart';
import '../../../core/layout/discard_guard.dart';
import '../../../core/layout/sub_page.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/role_chips.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/bible_books.dart';
import '../../../data/models/devotion_plan.dart';
import '../view_model/plan_compose_view_model.dart';
import 'devotion_tone.dart';

/// 묵상 모임 내용 구성 화면: 칸들(칸마다 읽을 범위)을 한 칸씩 넣는다.
/// 형태(기간 · 진행)와 시작일은 보기만 한다 (모임을 만들 때 정해진다).
/// [locked]는 글이 있을 수 있어 빼거나 옮기지 못하는 앞쪽 칸 수. 저장하면 true.
Future<bool?> showPlanCompose(
  BuildContext context, {
  required String churchId,
  required DevotionPlan plan,
  int locked = 0,
}) => Navigator.of(context, rootNavigator: true).push<bool>(
  MaterialPageRoute(
    builder: (_) => Builder(
      builder: (context) => SubPage(
        title: '',
        barTitle: '내용 구성',
        fallbackLocation: '',
        onBack: () => Navigator.of(context).maybePop(),
        child: ViewModelBuilder<PlanComposeViewModel>(
          create: (context) => PlanComposeViewModel(
            AppScope.read(context).devotionPlans,
            churchId,
            plan,
            locked: locked,
          ),
          builder: (context, vm) => DiscardGuard(
            isDirty: () => vm.dirty,
            listenable: vm,
            child: _Compose(vm: vm),
          ),
        ),
      ),
    ),
  ),
);

class _Compose extends StatelessWidget {
  const _Compose({required this.vm});

  final PlanComposeViewModel vm;

  Future<void> _save(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    if (await vm.save()) {
      nav.pop(true);
    } else if (vm.error != null) {
      showToastOn(messenger, vm.error!);
    }
  }

  Future<void> _add(BuildContext context) async {
    final code = await _showItemDialog(context, title: '칸 추가');
    if (code != null) vm.add(code);
  }

  Future<void> _edit(BuildContext context, int i) async {
    final code = await _showItemDialog(
      context,
      title: vm.preview.itemName(i),
      initial: vm.items[i],
    );
    if (code != null) vm.replace(i, code);
  }

  Future<void> _fill(BuildContext context) async {
    final codes = await showAppDialog<List<String>>(
      context,
      child: const _FillDialog(),
    );
    if (codes != null) vm.addAll(codes);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: vm,
    builder: (context, _) {
      final palette = context.palette;
      final p = vm.preview;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LabeledField(
                    label: '형태',
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        p.typeLabel,
                        style: TextStyle(color: palette.ink),
                      ),
                    ),
                  ),
                  if (p.scheduled) ...[
                    const SizedBox(height: 12),
                    LabeledField(
                      label: '시작일',
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          fmtDate(p.startDate),
                          style: TextStyle(color: palette.ink),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 18, 0, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.composing
                                ? '커리큘럼'
                                : p.scheduled
                                ? '커리큘럼 ${p.count} · ${fmtDate(p.startDate)} ~ ${fmtDate(p.endDate)}'
                                : '커리큘럼 ${p.count}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: vm.full ? null : () => _fill(context),
                          icon: const Icon(AppIcons.listView, size: 16),
                          label: const Text('범위로 채우기'),
                        ),
                      ],
                    ),
                  ),
                  if (vm.items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      child: Text(
                        '칸 없음',
                        style: TextStyle(color: palette.muted),
                      ),
                    ),
                  for (var i = 0; i < vm.items.length; i++)
                    _ItemRow(
                      plan: p,
                      index: i,
                      locked: !vm.canRemove(i),
                      onTap: () => _edit(context, i),
                      onUp: vm.canMove(i, -1) ? () => vm.move(i, -1) : null,
                      onDown: vm.canMove(i, 1) ? () => vm.move(i, 1) : null,
                      onRemove: vm.canRemove(i) ? () => vm.remove(i) : null,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                    child: OutlinedButton.icon(
                      onPressed: vm.full ? null : () => _add(context),
                      icon: const Icon(AppIcons.plus, size: 16),
                      label: const Text('칸 추가'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('취소'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: vm.busy || !vm.dirty ? null : () => _save(context),
                child: const Text('저장'),
              ),
            ],
          ),
        ],
      );
    },
  );
}

/// 커리큘럼 한 칸: 칸 이름(날짜) · 읽을 범위, 누르면 고치고 오른쪽 메뉴로 옮기기 · 빼기.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.plan,
    required this.index,
    required this.locked,
    required this.onTap,
    this.onUp,
    this.onDown,
    this.onRemove,
  });

  final DevotionPlan plan;
  final int index;
  final bool locked;

  /// 범위 고치기 (자유형 구성은 고칠 것이 없어 null).
  final VoidCallback? onTap;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final i = index;
    final date = !plan.scheduled
        ? ''
        : plan.unit == PlanUnit.week
        ? '${fmtDate(plan.dateOf(i))} ~ ${fmtDate(plan.lastDateOf(i))}'
        : fmtDate(plan.dateOf(i));
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 4, 6),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plan.itemName(i),
                    style: TextStyle(
                      color: palette.devotion,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (date.isNotEmpty)
                    Text(
                      date,
                      style: TextStyle(fontSize: 12, color: palette.muted),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Text(
                plan.labelOf(i),
                style: TextStyle(color: palette.ink),
              ),
            ),
            PopupMenuButton<VoidCallback>(
              icon: Icon(AppIcons.caretUpDown, size: 18, color: palette.muted),
              onSelected: (f) => f(),
              itemBuilder: (_) => [
                if (onTap != null)
                  PopupMenuItem(value: onTap, child: const Text('수정')),
                PopupMenuItem(
                  value: onUp,
                  enabled: onUp != null,
                  child: const Text('위로'),
                ),
                PopupMenuItem(
                  value: onDown,
                  enabled: onDown != null,
                  child: const Text('아래로'),
                ),
                PopupMenuItem(
                  value: onRemove,
                  enabled: onRemove != null,
                  child: Text(locked ? '삭제 (글 있음)' : '삭제'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 칸 하나의 읽을 범위를 고르는 대화상자. 확인하면 저장 형식("0:1-3,1:1-2").
Future<String?> _showItemDialog(
  BuildContext context, {
  required String title,
  String? initial,
}) => showAppDialog<String>(
  context,
  maxWidth: 560,
  child: _ItemDialog(title: title, initial: initial),
);

class _ItemDialog extends StatefulWidget {
  const _ItemDialog({required this.title, this.initial});

  final String title;
  final String? initial;

  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  late final List<ReadingRange> _ranges = [
    for (final c in (widget.initial ?? '').split(',')) ?ReadingRange.parse(c),
  ];

  @override
  void initState() {
    super.initState();
    if (_ranges.isEmpty) _ranges.add(const ReadingRange(0, 1, 1));
  }

  void _set(int i, ReadingRange r) => setState(() => _ranges[i] = r);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      DialogTitle(widget.title),
      for (final (i, r) in _ranges.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: _Dropdown(
                  value: r.book,
                  items: [
                    for (var b = 0; b < bibleBooks.length; b++)
                      (b, bibleBooks[b]),
                  ],
                  onChanged: (b) =>
                      _set(i, ReadingRange(b, 1, bibleChapterCounts[b])),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _Dropdown(
                  key: ValueKey('from$i/${r.book}'),
                  value: r.from,
                  items: [
                    for (var c = 1; c <= bibleChapterCounts[r.book]; c++)
                      (c, '$c장'),
                  ],
                  onChanged: (c) =>
                      _set(i, ReadingRange(r.book, c, r.to < c ? c : r.to)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text('~'),
              ),
              Expanded(
                flex: 2,
                child: _Dropdown(
                  key: ValueKey('to$i/${r.book}/${r.from}'),
                  value: r.to,
                  items: [
                    for (var c = r.from; c <= bibleChapterCounts[r.book]; c++)
                      (c, '$c장'),
                  ],
                  onChanged: (c) => _set(i, ReadingRange(r.book, r.from, c)),
                ),
              ),
              IconButton(
                onPressed: _ranges.length <= 1
                    ? null
                    : () => setState(() => _ranges.removeAt(i)),
                icon: const Icon(AppIcons.x, size: 18),
              ),
            ],
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _ranges.length >= 5
              ? null
              : () => setState(() {
                  final last = _ranges.last;
                  // 이어지는 다음 권을 기본으로 둔다.
                  final b = last.book + 1 < bibleBooks.length
                      ? last.book + 1
                      : last.book;
                  _ranges.add(ReadingRange(b, 1, 1));
                }),
          icon: const Icon(AppIcons.plus, size: 16),
          label: const Text('범위 추가'),
        ),
      ),
      DialogActions(
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(_ranges.map((r) => r.code).join(',')),
            child: const Text('확인'),
          ),
        ],
      ),
    ],
  );
}

/// 범위를 한 번에 고르는 묶음.
const _presets = <(String, int, int)>[
  ('성경 전체', 0, 65),
  ('구약', 0, 38),
  ('신약', 39, 65),
  ('사복음서', 39, 42),
  ('시편', 18, 18),
  ('잠언', 19, 19),
];

/// 범위로 채우기: 권 · 장 범위를 한 칸 분량씩 나눠 끝에 더한다. 확인하면 칸들의 목록.
class _FillDialog extends StatefulWidget {
  const _FillDialog();

  @override
  State<_FillDialog> createState() => _FillDialogState();
}

class _FillDialogState extends State<_FillDialog> {
  static const _maxPer = 30;

  // 기본: 마태복음 전체를 한 칸 한 장.
  int _startBook = 39;
  int _startChapter = 1;
  int _endBook = 39;
  int _endChapter = 28;
  int _per = 1;

  List<String> get _codes => DevotionPlan.buildReadings(
    startBook: _startBook,
    startChapter: _startChapter,
    endBook: _endBook,
    endChapter: _endChapter,
    perDay: _per,
  );

  void _setStart(int book, int chapter) => setState(() {
    _startBook = book;
    _startChapter = chapter.clamp(1, bibleChapterCounts[book]);
    if (_endBook < _startBook ||
        (_endBook == _startBook && _endChapter < _startChapter)) {
      _endBook = _startBook;
      _endChapter = bibleChapterCounts[_startBook];
    }
  });

  void _setEnd(int book, int chapter) => setState(() {
    _endBook = book;
    _endChapter = chapter.clamp(1, bibleChapterCounts[book]);
    if (_endBook < _startBook ||
        (_endBook == _startBook && _endChapter < _startChapter)) {
      _startBook = _endBook;
      _startChapter = 1;
    }
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final codes = _codes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const DialogTitle('범위로 채우기'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, first, last) in _presets)
              AffiliationChoiceChip(
                label: label,
                selected:
                    _startBook == first &&
                    _startChapter == 1 &&
                    _endBook == last &&
                    _endChapter == bibleChapterCounts[last],
                onTap: () => setState(() {
                  _startBook = first;
                  _startChapter = 1;
                  _endBook = last;
                  _endChapter = bibleChapterCounts[last];
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: '시작',
          stacked: true,
          child: _ChapterPicker(
            book: _startBook,
            chapter: _startChapter,
            onChanged: _setStart,
          ),
        ),
        const SizedBox(height: 12),
        LabeledField(
          label: '끝',
          stacked: true,
          child: _ChapterPicker(
            book: _endBook,
            chapter: _endChapter,
            onChanged: _setEnd,
          ),
        ),
        const SizedBox(height: 12),
        LabeledField(
          label: '한 칸 분량',
          stacked: true,
          child: Row(
            children: [
              IconButton.outlined(
                onPressed: _per <= 1 ? null : () => setState(() => _per--),
                icon: const Icon(AppIcons.minus, size: 16),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  '$_per장',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              IconButton.outlined(
                onPressed: _per >= _maxPer
                    ? null
                    : () => setState(() => _per++),
                icon: const Icon(AppIcons.plus, size: 16),
              ),
              const SizedBox(width: 12),
              Text('${codes.length}칸', style: TextStyle(color: palette.muted)),
            ],
          ),
        ),
        DialogActions(
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: codes.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(codes),
              child: const Text('추가'),
            ),
          ],
        ),
      ],
    );
  }
}

/// 권 · 장 고르기 (드롭다운 두 개).
class _ChapterPicker extends StatelessWidget {
  const _ChapterPicker({
    required this.book,
    required this.chapter,
    required this.onChanged,
  });

  final int book;
  final int chapter;
  final void Function(int book, int chapter) onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 3,
        child: _Dropdown(
          value: book,
          items: [
            for (var b = 0; b < bibleBooks.length; b++) (b, bibleBooks[b]),
          ],
          onChanged: (b) => onChanged(b, 1),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 2,
        child: _Dropdown(
          key: ValueKey('ch$book/$chapter'),
          value: chapter,
          items: [
            for (var c = 1; c <= bibleChapterCounts[book]; c++) (c, '$c장'),
          ],
          onChanged: (c) => onChanged(book, c),
        ),
      ),
    ],
  );
}

/// 숫자 값을 고르는 드롭다운.
class _Dropdown extends StatelessWidget {
  const _Dropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final int value;
  final List<(int, String)> items;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
    key: ValueKey('dd$value/${items.length}'),
    initialValue: value,
    isExpanded: true,
    menuMaxHeight: 420,
    items: [
      for (final (v, label) in items)
        DropdownMenuItem(value: v, child: Text(label)),
    ],
    onChanged: (v) => v == null ? null : onChanged(v),
  );
}
