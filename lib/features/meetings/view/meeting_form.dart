import 'package:flutter/material.dart';

import '../../../core/widgets/role_chips.dart';

import '../../../core/widgets/labeled_field.dart';

import 'package:flutter/services.dart';

import '../../../app/app_scope.dart';
import '../../../core/icons.dart';
import '../../../core/layout/discard_guard.dart';
import '../../../core/layout/sub_page.dart';
import '../../../core/widgets/choice_row.dart';
import '../../../core/widgets/app_date_picker.dart';
import '../../../core/widgets/thumbnail_field.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/meeting.dart';
import '../../../data/models/member.dart';
import 'meeting_format.dart';

/// 모임 만들기 · 수정에서 입력한 값.
class MeetingFormResult {
  const MeetingFormResult({
    required this.title,
    required this.description,
    required this.place,
    required this.date,
    this.endDate,
    required this.capacity,
    this.fee = 0,
    this.needsApproval = false,
    this.imageUrl = '',
    this.affiliationIds = const [],
  });

  /// 공개 범위(소속들). 비어 있으면 교회 전체.
  final List<String> affiliationIds;
  final String imageUrl;
  final String title;
  final String description;
  final String place;
  final DateTime date;

  /// 기간 모임의 끝. 하루 일시이면 null.
  final DateTime? endDate;
  final int capacity;

  /// 회비 (원). 0이면 무료.
  final int fee;

  /// 입장 조건: 참여 신청을 모임장이 승인해야 하는가.
  final bool needsApproval;
}

/// 모임 만들기 · 수정 화면. 중보기도 요청 · 말씀묵상 작성과 같은 모양의 페이지(상단 탭 + 카드 두 장)다. 취소하면 null.
Future<MeetingFormResult?> showMeetingForm(
  BuildContext context, {
  Meeting? initial,
  required Member me,
  required Future<String?> Function(String fileName, Uint8List bytes) upload,
}) => Navigator.of(context, rootNavigator: true).push<MeetingFormResult>(
  MaterialPageRoute(
    builder: (_) => Builder(
      builder: (context) => SubPage(
        title: '',
        barTitle: initial == null ? '모임 만들기' : '모임 수정',
        fallbackLocation: '',
        onBack: () => Navigator.of(context).maybePop(),
        child: _Form(initial: initial, me: me, upload: upload),
      ),
    ),
  ),
);

class _Form extends StatefulWidget {
  const _Form({this.initial, required this.me, required this.upload});

  final Meeting? initial;
  final Member me;
  final Future<String?> Function(String fileName, Uint8List bytes) upload;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _image = TextEditingController(text: widget.initial?.imageUrl);
  late final _place = TextEditingController(text: widget.initial?.place);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late final _capacity = TextEditingController(
    text: '${widget.initial?.capacity ?? 8}',
  );
  late final _fee = TextEditingController(
    text: (widget.initial?.fee ?? 0) > 0 ? '${widget.initial!.fee}' : '',
  );
  // 회비 유무를 먼저 고르고, 있으면 금액을 입력한다.
  late bool _hasFee = (widget.initial?.fee ?? 0) > 0;
  late bool _needsApproval = widget.initial?.needsApproval ?? false;
  late final Set<String> _affiliationIds = {...?widget.initial?.affiliationIds};
  late DateTime _date =
      widget.initial?.date ??
      DateTime.now()
          .add(const Duration(days: 7))
          .copyWith(
            hour: 19,
            minute: 30,
            second: 0,
            millisecond: 0,
            microsecond: 0,
          );

  // 일시(하루) 또는 기간(시작 ~ 종료) 중 하나를 고른다.
  late bool _period = widget.initial?.endDate != null;
  late DateTime _end =
      widget.initial?.endDate ?? _date.add(const Duration(hours: 2));

  @override
  void dispose() {
    _image.dispose();
    _title.dispose();
    _place.dispose();
    _description.dispose();
    _capacity.dispose();
    _fee.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({required bool end}) async {
    final base = end ? _endValue : _date;
    final label = end ? '종료' : (_period ? '시작' : '모임');
    final now = DateTime.now();
    final day = await showAppDatePicker(
      context,
      initialDate: base,
      firstDate: end && _date.isAfter(now) ? _date : now,
      lastDate: DateTime(2100),
      title: '$label 날짜',
    );
    if (day == null || !mounted) return;
    DateTime dateAt(TimeOfDay time) =>
        DateTime(day.year, day.month, day.day, time.hour, time.minute);
    final time = await showAppTimePicker(
      context,
      initialTime: TimeOfDay.fromDateTime(base),
      title: '$label 시각',
      validate: (time) {
        final next = dateAt(time);
        if (next.isBefore(DateTime.now())) return '이미 지난 시각입니다.';
        if (end && next.isBefore(_date)) return '시작보다 이른 시각입니다.';
        return null;
      },
    );
    if (time == null || !mounted) return;
    final next = dateAt(time);
    setState(() => end ? _end = next : _setStart(next));
  }

  /// 시작을 바꾸면 끝이 시작보다 앞서지 않게 함께 밀어 준다.
  void _setStart(DateTime start) {
    _date = start;
    if (_end.isBefore(start)) _end = start.add(const Duration(hours: 2));
  }

  /// 저장된 종료가 시작보다 앞서면 시작과 같게 맞춘다.
  DateTime get _endValue => _end.isBefore(_date) ? _date : _end;

  void _save() {
    final initial = widget.initial;
    final now = DateTime.now();
    final end = _period ? _endValue : null;
    if ((_date != initial?.date && _date.isBefore(now)) ||
        (end != null && end != initial?.endDate && end.isBefore(now))) {
      showToast(context, '이미 지난 일정입니다. 날짜와 시각을 다시 선택해 주세요.');
      return;
    }
    Navigator.pop(
      context,
      MeetingFormResult(
        title: _title.text,
        description: _description.text,
        place: _place.text,
        date: _date,
        endDate: end,
        capacity: int.tryParse(_capacity.text) ?? 0,
        fee: _hasFee ? (int.tryParse(_fee.text) ?? 0) : 0,
        needsApproval: _needsApproval,
        imageUrl: _image.text,
        affiliationIds: _affiliationIds.toList()..sort(),
      ),
    );
  }

  Widget _stamp(DateTime date, {required bool end}) {
    final prefix = _period ? (end ? '종료  ' : '시작  ') : '';
    final weekday = '월화수목금토일'[date.weekday - 1];
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return OutlinedButton.icon(
      onPressed: () => _pickDateTime(end: end),
      style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
      icon: const Icon(AppIcons.calendarBlank, size: 18),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('$prefix${date.month}/${date.day}($weekday) $hour:$minute'),
      ),
    );
  }

  bool get _dirty {
    final i = widget.initial;
    return _title.text != (i?.title ?? '') ||
        _place.text != (i?.place ?? '') ||
        _description.text != (i?.description ?? '') ||
        _image.text != (i?.imageUrl ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return DiscardGuard(
      isDirty: () => _dirty,
      listenable: Listenable.merge([_title, _place, _description, _image]),
      child: _content(context),
    );
  }

  Widget _content(BuildContext context) {
    const cardPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 24);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 본문 카드: 썸네일 · 일정 · 제목 · 소개.
        Card(
          child: Padding(
            padding: cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ThumbnailField(
                  controller: _image,
                  name: _title.text,
                  upload: widget.upload,
                  label: '썸네일',
                  aspectRatio: meetingThumbRatio,
                ),
                const SizedBox(height: 20),
                LabeledField(
                  label: '제목',
                  child: TextField(
                    controller: _title,
                    maxLength: Meeting.maxTitle,
                    decoration: const InputDecoration(counterText: ''),
                  ),
                ),
                const SizedBox(height: 8),
                // 이름표 없이 입력칸 안의 힌트로 안내한다.
                TextField(
                  controller: _description,
                  minLines: 6,
                  maxLines: 16,
                  maxLength: Meeting.maxDescription,
                  decoration: const InputDecoration(
                    hintText: '소개를 적어주세요',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // 설정 카드: 일정 · 장소 · 정원 · 회비 · 입장 조건과 저장.
        Card(
          child: Padding(
            padding: cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 일시(하루) 또는 기간(시작 ~ 종료).
                ChoiceRow<bool>(
                  label: '날짜',
                  options: const [
                    ChoiceOption(false, '일시'),
                    ChoiceOption(true, '기간'),
                  ],
                  value: _period,
                  onChanged: (v) => setState(() => _period = v),
                ),
                const SizedBox(height: 8),
                LabeledField(
                  label: null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _stamp(_date, end: false),
                      if (_period) ...[
                        const SizedBox(height: 8),
                        _stamp(_endValue, end: true),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LabeledField(
                  label: '장소',
                  child: TextField(
                    controller: _place,
                    maxLength: Meeting.maxPlace,
                    decoration: const InputDecoration(counterText: ''),
                  ),
                ),
                const SizedBox(height: 8),
                LabeledField(
                  label: '정원',
                  child: TextField(
                    controller: _capacity,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(hintText: '모임장 포함'),
                  ),
                ),
                const SizedBox(height: 16),
                ChoiceRow<bool>(
                  label: '회비',
                  options: const [
                    ChoiceOption(false, '없음'),
                    ChoiceOption(true, '있음'),
                  ],
                  value: _hasFee,
                  onChanged: (v) => setState(() => _hasFee = v),
                ),
                const SizedBox(height: 8),
                // 회비 금액 칸은 늘 보이고, 회비가 "있음"일 때만 입력할 수 있다 (아니면 흐리게 막힌다).
                Opacity(
                  opacity: _hasFee ? 1 : 0.45,
                  child: LabeledField(
                    label: '회비 금액',
                    child: TextField(
                      controller: _fee,
                      enabled: _hasFee,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(suffixText: '원'),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // 입장 조건: 모임장이 참여 신청을 승인해야 하는가.
                // 선택지 글자("모임장 승인")는 잘리지 않는다 (좁으면 줄을 바꾼다).
                ChoiceRow<bool>(
                  label: '입장 조건',
                  roomy: true,
                  options: const [
                    ChoiceOption(false, '자유 참여'),
                    ChoiceOption(true, '모임장 승인'),
                  ],
                  value: _needsApproval,
                  onChanged: (v) => setState(() => _needsApproval = v),
                ),
                const SizedBox(height: 16),
                // 공개 범위: 참여할 수 있는 소속들 (여러 개 선택). 교역자 이상은 하나도 고르지 않으면 교회 전체다.
                StreamBuilder<List<Affiliation>>(
                  stream: AppScope.read(context).affiliations
                      .affiliations(widget.me.churchId),
                  builder: (context, snap) {
                    final staff = widget.me.isStaff;
                    final list = [
                      for (final a in snap.data ?? const <Affiliation>[])
                        if (staff || widget.me.affiliationIds.contains(a.id)) a,
                    ];
                    // 고를 수 있는 소속이 없고 교역자도 아니면 늘 교회 전체다.
                    if (list.isEmpty && !staff) return const SizedBox.shrink();
                    // 교역자가 아니면 교회 전체는 고를 수 없다: 고른 소속이 없으면 첫 소속이 골라진다.
                    if (!staff && _affiliationIds.isEmpty) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          setState(() => _affiliationIds.add(list.first.id));
                        }
                      });
                    }
                    return LabeledField(
                      label: '공개 범위',
                      alignTop: true,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          // 전체: 소속을 하나도 고르지 않은 상태 (교역자만).
                          if (staff)
                            AffiliationChoiceChip(
                              label: '전체',
                              selected: _affiliationIds.isEmpty,
                              onTap: () =>
                                  setState(() => _affiliationIds.clear()),
                            ),
                          for (final a in list)
                            AffiliationChoiceChip(
                              label: a.name,
                              selected: _affiliationIds.contains(a.id),
                              onTap: () => setState(() {
                                if (!_affiliationIds.contains(a.id)) {
                                  _affiliationIds.add(a.id);
                                } else if (staff ||
                                    _affiliationIds.length > 1) {
                                  // 교역자가 아니면 마지막 하나는 풀 수 없다 (소속 없는 교회 전체는 고를 수 없다).
                                  _affiliationIds.remove(a.id);
                                }
                              }),
                            ),
                        ],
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
                    FilledButton(onPressed: _save, child: const Text('저장')),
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
