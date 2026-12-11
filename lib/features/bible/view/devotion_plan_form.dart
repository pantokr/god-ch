import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../core/format.dart';
import '../../../core/icons.dart';
import '../../../core/layout/discard_guard.dart';
import '../../../core/layout/sub_page.dart';
import '../../../core/mvvm/view_model_builder.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/app_date_picker.dart';
import '../../../core/widgets/char_counter.dart';
import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/role_chips.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/bible_books.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/member.dart';
import '../view_model/devotion_plan_form_view_model.dart';

/// 묵상 모임 만들기 · 수정 화면 (상단 탭이 없는 전체 화면). 저장하면 true.
Future<bool?> showDevotionPlanForm(
  BuildContext context, {
  required Member me,
  DevotionPlan? initial,
}) => Navigator.of(context, rootNavigator: true).push<bool>(
  MaterialPageRoute(
    builder: (_) => Builder(
      builder: (context) => SubPage(
        title: '',
        barTitle: initial == null ? '묵상 모임 만들기' : '묵상 모임 수정',
        fallbackLocation: '',
        onBack: () => Navigator.of(context).maybePop(),
        child: ViewModelBuilder<DevotionPlanFormViewModel>(
          create: (context) => DevotionPlanFormViewModel(
            AppScope.read(context).devotionPlans,
            me.churchId,
            me: me,
            initial: initial,
          ),
          builder: (context, vm) => _Form(vm: vm),
        ),
      ),
    ),
  ),
);

/// 범위를 한 번에 고르는 묶음.
const _presets = <(String, int, int)>[
  ('성경 전체', 0, 65),
  ('구약', 0, 38),
  ('신약', 39, 65),
  ('사복음서', 39, 42),
  ('시편', 18, 18),
  ('잠언', 19, 19),
];

class _Form extends StatefulWidget {
  const _Form({required this.vm});

  final DevotionPlanFormViewModel vm;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  DevotionPlanFormViewModel get vm => widget.vm;
  late final _title = TextEditingController(text: vm.initial?.title ?? '');
  late final _description = TextEditingController(
    text: vm.initial?.description ?? '',
  );
  late final String _start = _snapshot();

  /// 처음 상태와 비교해 바뀐 것이 있는지 알기 위한 값 모음.
  String _snapshot() => [
    vm.startBook,
    vm.startChapter,
    vm.endBook,
    vm.endChapter,
    vm.perDay,
    (vm.affiliationIds.toList()..sort()).join(','),
    fmtDate(vm.startDate),
  ].join('|');

  late final Stream<List<Affiliation>> _affiliations = AppScope.read(context)
      .affiliations
      .affiliations(vm.churchId);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final ok = await vm.save(
      title: _title.text,
      description: _description.text,
    );
    if (ok) {
      nav.pop(true);
    } else if (vm.error != null) {
      showToastOn(messenger, vm.error!);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showAppDatePicker(
      context,
      initialDate: vm.startDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      title: '시작일',
    );
    if (d != null) vm.setStartDate(d);
  }

  @override
  Widget build(BuildContext context) {
    return DiscardGuard(
      isDirty: () =>
          _title.text != (vm.initial?.title ?? '') ||
          _description.text != (vm.initial?.description ?? '') ||
          _snapshot() != _start,
      listenable: Listenable.merge([_title, _description, vm]),
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => _content(context),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final palette = context.palette;
    final readings = vm.readings;
    final preview = DevotionPlan(
      id: '',
      title: '',
      startDate: vm.startDate,
      readings: readings,
    );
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
                  label: '제목',
                  child: TextField(
                    controller: _title,
                    maxLength: DevotionPlan.maxTitle,
                    buildCounter: charCounter,
                  ),
                ),
                const SizedBox(height: 12),
                LabeledField(
                  label: '소개',
                  alignTop: true,
                  child: TextField(
                    controller: _description,
                    minLines: 2,
                    maxLines: 6,
                    maxLength: DevotionPlan.maxDescription,
                    buildCounter: charCounter,
                  ),
                ),
                const SizedBox(height: 12),
                StreamBuilder<List<Affiliation>>(
                  stream: _affiliations,
                  builder: (context, snap) {
                    final staff = vm.me.isStaff;
                    final list = [
                      for (final a in snap.data ?? const <Affiliation>[])
                        if (staff || vm.me.affiliationIds.contains(a.id)) a,
                    ];
                    return LabeledField(
                      label: '공개 소속',
                      alignTop: true,
                      child: list.isEmpty
                          ? Text(
                              '소속 없음',
                              style: TextStyle(color: palette.muted),
                            )
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final a in list)
                                  AffiliationChoiceChip(
                                    label: a.name,
                                    selected: vm.affiliationIds.contains(a.id),
                                    onTap: () => vm.toggleAffiliation(a.id),
                                  ),
                              ],
                            ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledField(
                  label: '범위',
                  alignTop: true,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (label, first, last) in _presets)
                        AffiliationChoiceChip(
                          label: label,
                          selected:
                              vm.startBook == first &&
                              vm.startChapter == 1 &&
                              vm.endBook == last &&
                              vm.endChapter == bibleChapterCounts[last],
                          onTap: () => vm.setBooks(first, last),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LabeledField(
                  label: '시작',
                  child: _ChapterPicker(
                    book: vm.startBook,
                    chapter: vm.startChapter,
                    onChanged: vm.setStart,
                  ),
                ),
                const SizedBox(height: 12),
                LabeledField(
                  label: '끝',
                  child: _ChapterPicker(
                    book: vm.endBook,
                    chapter: vm.endChapter,
                    onChanged: vm.setEnd,
                  ),
                ),
                const SizedBox(height: 12),
                LabeledField(
                  label: '하루 분량',
                  child: Row(
                    children: [
                      IconButton.outlined(
                        onPressed: vm.perDay <= 1
                            ? null
                            : () => vm.setPerDay(vm.perDay - 1),
                        icon: const Icon(AppIcons.minus, size: 16),
                      ),
                      SizedBox(
                        width: 64,
                        child: Text(
                          '${vm.perDay}장',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      IconButton.outlined(
                        onPressed:
                            vm.perDay >= DevotionPlanFormViewModel.maxPerDay
                            ? null
                            : () => vm.setPerDay(vm.perDay + 1),
                        icon: const Icon(AppIcons.plus, size: 16),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                LabeledField(
                  label: '시작일',
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(AppIcons.calendar, size: 16),
                      label: Text(fmtDate(vm.startDate)),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // 읽기표 미리보기: 일수 · 끝나는 날과 처음 며칠.
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.brand.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: readings.isEmpty
                        ? Text('범위 확인', style: TextStyle(color: palette.muted))
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${readings.length}일 · ${fmtDate(preview.startDate)} ~ ${fmtDate(preview.endDate)}',
                                style: TextStyle(
                                  color: readings.length > DevotionPlan.maxDays
                                      ? Theme.of(context).colorScheme.error
                                      : palette.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (var d = 0; d < readings.length && d < 3; d++)
                                Text(
                                  '${d + 1}일차  ${preview.labelOf(d)}',
                                  style: TextStyle(color: palette.muted),
                                ),
                              if (readings.length > 3)
                                Text(
                                  '…',
                                  style: TextStyle(color: palette.muted),
                                ),
                            ],
                          ),
                  ),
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
                          vm.busy ||
                              readings.isEmpty ||
                              vm.affiliationIds.isEmpty
                          ? null
                          : _save,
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
        child: DropdownButtonFormField<int>(
          key: ValueKey('book$book'),
          initialValue: book,
          isExpanded: true,
          menuMaxHeight: 420,
          items: [
            for (var b = 0; b < bibleBooks.length; b++)
              DropdownMenuItem(value: b, child: Text(bibleBooks[b])),
          ],
          onChanged: (b) => b == null ? null : onChanged(b, 1),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 2,
        child: DropdownButtonFormField<int>(
          key: ValueKey('ch$book/$chapter'),
          initialValue: chapter,
          isExpanded: true,
          menuMaxHeight: 420,
          items: [
            for (var c = 1; c <= bibleChapterCounts[book]; c++)
              DropdownMenuItem(value: c, child: Text('$c장')),
          ],
          onChanged: (c) => c == null ? null : onChanged(book, c),
        ),
      ),
    ],
  );
}
