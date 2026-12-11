import '../../../core/icons.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/widgets/toast.dart';

import '../../../core/widgets/labeled_field.dart';

import '../../../core/layout/discard_guard.dart';
import '../../../core/mvvm/view_model.dart';
import '../../../core/theme.dart';
import '../../../data/models/affiliation.dart';
import '../../../data/models/member.dart';
import '../../../core/widgets/thumbnail_avatar.dart';
import '../../../core/widgets/thumbnail_field.dart';
import '../../../core/widgets/app_inputs.dart';

/// 한 교회 안에서의 소속 정보를 고치는 칸. 고칠 수 있는 항목은 권한에 따라 다르다.
class MembershipEditor {
  const MembershipEditor({
    required this.member,
    required this.affiliations,
    this.canRole = false,
    this.canStatus = false,
  });

  final Member member;

  /// 이 교회에 있는 소속 전체.
  final List<Affiliation> affiliations;
  final bool canRole;
  final bool canStatus;

  /// 상태를 실제로 고칠 수 있는가: 이미 승인된 사람의 상태는 바꾸지 못하고 역할 · 소속만 바꾼다.
  bool get statusEditable =>
      canStatus && member.status != MemberStatus.approved;
}

/// 한 교회에서 바뀐 항목. 바뀌지 않은 항목은 null이다.
class MembershipChange {
  const MembershipChange(
    this.member, {
    this.affiliationIds,
    this.role,
    this.status,
  });

  final Member member;
  final List<String>? affiliationIds;
  final Role? role;
  final MemberStatus? status;

  bool get isEmpty => affiliationIds == null && role == null && status == null;
}

class MemberDetailResult {
  const MemberDetailResult({
    required this.name,
    required this.phone,
    this.photoUrl = '',
    required this.changes,
  });

  final String name;
  final String phone;
  final String photoUrl;
  final List<MembershipChange> changes;
}

/// 회원 상세 관리: 이름·전화번호와 교회별 역할·상태.
/// 교회 운영자(교회 안)와 앱 운영자(전체 회원)가 같은 창을 쓴다.
class MemberDetailDialog extends StatefulWidget {
  const MemberDetailDialog({
    super.key,
    required this.vm,
    required this.title,
    this.subtitle = '',
    required this.name,
    required this.phone,
    this.photoUrl = '',
    this.onUploadPhoto,
    required this.memberships,
    required this.onSave,
    this.canEditProfile = true,
    this.showChurchNames = false,
    this.onRemove,
    this.onBlock,
    this.onRemoveFrom,
    this.onWithdraw,
    this.showHeader = true,
  });

  /// 위쪽의 사진 · 이름 머리를 보인다 (상세 페이지에서는 이미 있어 감춘다).
  final bool showHeader;

  /// 저장 중·오류 표시에 쓴다.
  final ViewModel vm;
  final String title;

  /// 제목 아래 보조 문구 (로그인 아이디).
  final String subtitle;
  final String name;
  final String phone;
  final String photoUrl;

  /// 썸네일을 올리는 함수. null이면 썸네일은 보여주기만 하고 바꾸지 못한다 (앱 운영자만 바꾼다).
  final Future<String?> Function(String fileName, Uint8List bytes)?
  onUploadPhoto;
  final List<MembershipEditor> memberships;
  final Future<bool> Function(MemberDetailResult result) onSave;

  /// 이름·전화번호를 고칠 수 있는가.
  final bool canEditProfile;

  /// 여러 교회에 속할 수 있는 화면(앱 운영자)에서 교회 이름을 제목으로 보여준다.
  final bool showChurchNames;

  /// 회원을 추방한다 (확인까지 거친 뒤 지웠으면 true). null이면 추방 버튼을 보이지 않는다.
  final Future<bool> Function()? onRemove;

  /// 회원을 차단 목록에 올린다 (추방과 같은 방식). null이면 차단 버튼을 보이지 않는다.
  final Future<bool> Function()? onBlock;

  /// 회원을 한 교회에서 강제로 추방한다 (앱 운영자). 확인까지 거친 뒤 내보냈으면 true. null이면 버튼을 보이지 않는다.
  final Future<bool> Function(Member member)? onRemoveFrom;

  /// 회원을 앱에서 강제로 탈퇴시킨다 (앱 운영자). 확인까지 거친 뒤 탈퇴시켰으면 true. null이면 버튼을 보이지 않는다.
  final Future<bool> Function()? onWithdraw;

  static const roleLabel = {
    Role.member: '교인',
    Role.staff: '교역자',
    Role.admin: '교회 관리자',
  };
  static const statusLabel = {
    MemberStatus.pending: '승인 대기',
    MemberStatus.approved: '승인됨',
    MemberStatus.disabled: '비활성',
    MemberStatus.removed: '추방됨',
  };

  @override
  State<MemberDetailDialog> createState() => _MemberDetailDialogState();
}

class _MemberDetailDialogState extends State<MemberDetailDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _phone = TextEditingController(text: widget.phone);
  late final _photo = TextEditingController(text: widget.photoUrl);
  late final List<Set<String>> _affs = [
    for (final m in widget.memberships) {...m.member.affiliationIds},
  ];
  late final List<Role> _roles = [
    for (final m in widget.memberships) m.member.role,
  ];
  late final List<MemberStatus> _statuses = [
    for (final m in widget.memberships) m.member.status,
  ];

  @override
  void initState() {
    super.initState();
    widget.vm.clearError();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _photo.dispose();
    super.dispose();
  }

  bool _sameIds(Iterable<String> a, Iterable<String> b) {
    final x = a.toSet();
    final y = b.toSet();
    return x.length == y.length && x.containsAll(y);
  }

  /// 고쳤지만 저장하지 않은 내용이 있는가 (이름 · 전화번호 · 사진 · 교회별 소속 · 역할 · 상태).
  bool get _dirty {
    if (_name.text.trim() != widget.name.trim() ||
        _phone.text.trim() != widget.phone.trim() ||
        _photo.text.trim() != widget.photoUrl.trim()) {
      return true;
    }
    for (var i = 0; i < widget.memberships.length; i++) {
      final e = widget.memberships[i];
      final m = e.member;
      if (!_sameIds(_affs[i], m.affiliationIds) ||
          (e.canRole && _roles[i] != m.role) ||
          (e.statusEditable && _statuses[i] != m.status)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final changes = <MembershipChange>[];
    for (var i = 0; i < widget.memberships.length; i++) {
      final e = widget.memberships[i];
      final m = e.member;
      final change = MembershipChange(
        m,
        affiliationIds: _sameIds(_affs[i], m.affiliationIds)
            ? null
            : [
                for (final a in e.affiliations)
                  if (_affs[i].contains(a.id)) a.id,
                // 삭제되었거나 보이지 않는 소속은 그대로 둔다.
                for (final id in m.affiliationIds)
                  if (!e.affiliations.any((a) => a.id == id)) id,
              ],
        role: e.canRole && _roles[i] != m.role ? _roles[i] : null,
        status: e.statusEditable && _statuses[i] != m.status
            ? _statuses[i]
            : null,
      );
      if (!change.isEmpty) changes.add(change);
    }
    final ok = await widget.onSave(
      MemberDetailResult(
        name: _name.text,
        phone: _phone.text,
        photoUrl: _photo.text,
        changes: changes,
      ),
    );
    if (!ok) return;
    navigator.pop();
    showToastOn(messenger, '저장했어요.');
  }

  Future<void> _remove() async {
    final navigator = Navigator.of(context);
    if (await widget.onRemove!()) navigator.pop();
  }

  Future<void> _removeFrom(Member m) async {
    final navigator = Navigator.of(context);
    if (await widget.onRemoveFrom!(m)) navigator.pop();
  }

  Future<void> _withdraw() async {
    final navigator = Navigator.of(context);
    if (await widget.onWithdraw!()) navigator.pop();
  }

  Future<void> _block() async {
    final navigator = Navigator.of(context);
    if (await widget.onBlock!()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) => DiscardGuard(
    isDirty: () => _dirty,
    listenable: Listenable.merge([_name, _phone, _photo]),
    child: _content(context),
  );

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: context.palette.muted);
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showHeader)
            Row(
              children: [
                ThumbnailAvatar(
                  name: widget.name,
                  url: widget.photoUrl,
                  radius: 24,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: theme.textTheme.titleLarge),
                      if (widget.subtitle.isNotEmpty)
                        Text(widget.subtitle, style: muted),
                    ],
                  ),
                ),
              ],
            ),
          if (widget.showHeader) const SizedBox(height: 20),
          // 본인이 입력한 정보(사진 · 이름 · 전화번호 · 주소 · 생년월일)는 고칠 수 있는 화면에서만 보인다.
          // 교회 회원 관리에서는 "상세"에서 보기만 하고, 이 창은 역할 · 소속 · 상태만 다룬다.
          if (widget.canEditProfile) ...[
            _Section(
              title: '기본 정보',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ThumbnailField(
                    controller: _photo,
                    name: widget.name,
                    label: '썸네일(프로필 사진)',
                    illustrations: true,
                    enabled: widget.onUploadPhoto != null,
                    upload: widget.onUploadPhoto ?? (_, _) async => null,
                  ),
                  AppField.spacer,
                  LabeledField(
                    label: '이름',
                    child: TextField(
                      controller: _name,
                      enabled: widget.canEditProfile,
                      maxLength: 30,
                      decoration: const InputDecoration(counterText: ''),
                    ),
                  ),
                  AppField.spacer,
                  LabeledField(
                    label: '전화번호',
                    child: TextField(
                      controller: _phone,
                      enabled: widget.canEditProfile,
                      keyboardType: TextInputType.phone,
                      maxLength: 20,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: widget.canEditProfile ? null : '미제공',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (widget.memberships.isEmpty)
            _Section(
              title: '소속 교회',
              child: Text('소속된 교회가 없어요.', style: muted),
            ),
          for (var i = 0; i < widget.memberships.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            _Section(
              title: widget.showChurchNames
                  ? widget.memberships[i].member.churchName
                  : '교회 정보',
              trailing: widget.onRemoveFrom == null
                  ? null
                  : TextButton.icon(
                      onPressed: widget.vm.busy
                          ? null
                          : () => _removeFrom(widget.memberships[i].member),
                      style: TextButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(AppIcons.userMinus, size: 16),
                      label: const Text('추방'),
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.memberships[i].canRole ||
                      widget.memberships[i].statusEditable)
                    Row(
                      children: [
                        if (widget.memberships[i].canRole)
                          Expanded(
                            child: AppDropdown<Role>(
                              value: _roles[i],
                              label: '역할',
                              items: [
                                for (final r in Role.values)
                                  DropdownMenuItem(
                                    value: r,
                                    child: Text(
                                      MemberDetailDialog.roleLabel[r]!,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _roles[i] = v!),
                            ),
                          ),
                        if (widget.memberships[i].canRole &&
                            widget.memberships[i].statusEditable)
                          const SizedBox(width: 12),
                        if (widget.memberships[i].statusEditable)
                          Expanded(
                            child: AppDropdown<MemberStatus>(
                              value: _statuses[i],
                              label: '상태',
                              items: [
                                // 추방은 따로 있는 추방 버튼으로 한다. 이미 추방된 사람일 때만 현재 상태로 보인다.
                                for (final s in MemberStatus.values)
                                  if (s != MemberStatus.removed ||
                                      _statuses[i] == MemberStatus.removed)
                                    DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        MemberDetailDialog.statusLabel[s] ??
                                            s.name,
                                      ),
                                    ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _statuses[i] = v!),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  Text('소속', style: muted),
                  if (widget.memberships[i].affiliations.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text('만들어진 소속이 없어요.', style: muted),
                    ),
                  for (final a in widget.memberships[i].affiliations)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(a.name),
                      // 교회 운영자는 모든 소속에 자동으로 속한다.
                      value: _roles[i] == Role.admin || _affs[i].contains(a.id),
                      onChanged: _roles[i] == Role.admin
                          ? null
                          : (v) => setState(() {
                              if (v ?? false) {
                                _affs[i].add(a.id);
                              } else {
                                _affs[i].remove(a.id);
                              }
                            }),
                    ),
                ],
              ),
            ),
          ],
          if (widget.onWithdraw != null) ...[
            const SizedBox(height: 16),
            _Section(
              title: '앱 탈퇴',
              danger: true,
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.vm.busy ? null : _withdraw,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(color: theme.colorScheme.error),
                  ),
                  icon: const Icon(AppIcons.signOut, size: 18),
                  label: const Text('강제 탈퇴'),
                ),
              ),
            ),
          ],
          if (widget.vm.error != null) ...[
            const SizedBox(height: 12),
            Text(
              widget.vm.error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (widget.onBlock != null)
                TextButton.icon(
                  onPressed: widget.vm.busy ? null : _block,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  icon: const Icon(AppIcons.prohibit, size: 18),
                  label: const Text('차단'),
                ),
              if (widget.onRemove != null) ...[
                TextButton.icon(
                  onPressed: widget.vm.busy ? null : _remove,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  icon: const Icon(AppIcons.userMinus, size: 18),
                  label: const Text('추방'),
                ),
                const Spacer(),
              ],
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('취소'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: widget.vm.busy ? null : _save,
                child: const Text('저장'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 상세 창의 한 구역: 옅은 면 위에 제목과 내용. [danger]이면 붉은 테두리.
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.trailing,
    this.danger = false,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final error = Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: palette.brand.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: danger ? error : palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 15, color: danger ? error : null),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          // 색이 깔린 구역 안의 목록 칸(ListTile) 오류를 막으려고 투명한 Material로 감싼다.
          Material(type: MaterialType.transparency, child: child),
        ],
      ),
    );
  }
}
