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
import '../../../data/models/affiliation.dart';
import '../../../data/models/devotion_plan.dart';
import '../../../data/models/member.dart';
import '../view_model/devotion_plan_form_view_model.dart';

/// 묵상 모임 만들기 · 정보 수정 화면 (제목 · 소개 · 공개 소속 · 기간 · 진행 · 시작일). 저장하면 모임 ID.
/// 기간 · 진행은 만들 때만 고르고(수정에서는 보기만), 시작일은 시작 전에만 고친다.
/// 칸은 내용 구성(`showPlanCompose`)에서 따로 넣는다.
Future<String?> showDevotionPlanForm(
  BuildContext context, {
  required Member me,
  DevotionPlan? initial,
}) => Navigator.of(context, rootNavigator: true).push<String>(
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

  String _snapshot() => (vm.affiliationIds.toList()..sort()).join(',');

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
    final id = await vm.save(
      title: _title.text,
      description: _description.text,
    );
    if (id != null) {
      nav.pop(id);
    } else if (vm.error != null) {
      showToastOn(messenger, vm.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DiscardGuard(
      isDirty: () =>
          _title.text != (vm.initial?.title ?? '') ||
          _description.text != (vm.initial?.description ?? '') ||
          _snapshot() != _start ||
          vm.typeDirty,
      listenable: Listenable.merge([_title, _description, vm]),
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => _content(context),
      ),
    );
  }

  Future<void> _pickStart(BuildContext context) async {
    final now = DateTime.now();
    final d = await showAppDatePicker(
      context,
      initialDate: vm.startDate,
      // 고칠 때는 아직 시작 전인 날(내일 이후)로만 옮긴다 (규칙도 같다).
      firstDate: vm.creating
          ? DateTime(now.year - 1)
          : DateTime(now.year, now.month, now.day + 1),
      lastDate: DateTime(now.year + 3),
      title: '시작일',
    );
    if (d != null) vm.setStartDate(d);
  }

  /// 기간 · 진행 · 시작일. 만들 때만 고르고, 수정에서는 형태를 보기만 한다.
  List<Widget> _typeFields(BuildContext context) {
    final palette = context.palette;
    Widget chips<T>(
      List<T> values,
      T selected,
      String Function(T) label,
      void Function(T) onTap,
    ) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          AffiliationChoiceChip(
            label: label(v),
            selected: v == selected,
            onTap: () => onTap(v),
          ),
      ],
    );
    final start = vm.unit.dated
        ? LabeledField(
            label: '시작일',
            child: Align(
              alignment: Alignment.centerLeft,
              child: vm.canChooseStart
                  ? OutlinedButton.icon(
                      onPressed: () => _pickStart(context),
                      icon: const Icon(AppIcons.calendar, size: 16),
                      label: Text(fmtDate(vm.startDate)),
                    )
                  : Text(
                      fmtDate(vm.startDate),
                      style: TextStyle(color: palette.ink),
                    ),
            ),
          )
        : null;
    if (!vm.canChooseType) {
      return [
        LabeledField(
          label: '형태',
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              vm.initial!.typeLabel,
              style: TextStyle(color: palette.ink),
            ),
          ),
        ),
        if (start != null) ...[const SizedBox(height: 12), start],
      ];
    }
    return [
      LabeledField(
        label: '기간',
        child: chips(
          const [true, false],
          vm.unit.dated,
          (d) => d ? '기간형' : '자유형',
          vm.setDated,
        ),
      ),
      if (vm.unit.dated) ...[
        const SizedBox(height: 12),
        LabeledField(
          label: '진행',
          child: chips(
            const [PlanUnit.day, PlanUnit.week],
            vm.unit,
            (u) => u.label,
            vm.setPace,
          ),
        ),
        const SizedBox(height: 12),
        ?start,
      ],
    ];
  }

  Widget _content(BuildContext context) {
    final palette = context.palette;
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
                const SizedBox(height: 12),
                ..._typeFields(context),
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
                      onPressed: vm.busy || vm.affiliationIds.isEmpty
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
