import '../../../data/models/activity_log.dart';
import '../../activity/data/activity_log_repository.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/widgets/default_avatars.dart';

import '../../../data/firestore_paths.dart';
import '../../../data/person_card_sync.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../../core/app_exception.dart';
import 'login_id.dart';

/// 가입할 때 받는 정보.
class SignUpData {
  const SignUpData({
    required this.loginId,
    required this.password,
    required this.name,
    required this.phone,
    required this.consentThirdParty,
  });

  final String loginId;
  final String password;
  final String name;
  final String phone;

  /// 개인정보 제3자(소속 교회) 제공 동의.
  final bool consentThirdParty;
}

/// 로그인 / 가입. 교회 입장 승인은 교회 쪽에서 따로 처리한다.
///
/// 로그인은 ID + 비밀번호다. Firebase Auth는 계정마다 이메일이 필요하므로, 가입자의 이메일은
/// 받지 않고 ID로 만든 가상 이메일([LoginId.aliasEmail])을 계정에 쓴다. 이 값은 저장하거나 보여주지 않는다.
/// (예전에 실제 이메일로 가입한 계정은 loginIds/{ID} 문서에 남은 email로 로그인한다.)
class AuthRepository {
  AuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  /// 활동 기록. 앱이 시작될 때 이어 준다 (활동 기록 저장소가 이 저장소를 쓰기 때문).
  ActivityLogRepository? activity;

  /// 로그인·로그아웃뿐 아니라 표시 이름 변경(reload) 같은 계정 변경에도 값이 나온다.
  Stream<User?> userChanges() => _auth.userChanges();

  String get uid => _auth.currentUser!.uid;

  /// 로그인한 계정의 이메일 (Google 계정). 없으면 null.
  String? get email => _auth.currentUser?.email;

  String get displayName {
    final user = _auth.currentUser;
    if (user == null) return '';
    final name = (user.displayName ?? '').trim();
    if (name.isNotEmpty) return name;
    return (user.email ?? '이름 없음').split('@').first;
  }

  /// 앱 운영자 계정인가 (계정의 platformAdmin 클레임).
  Future<bool> hasOperatorClaim([User? user]) async {
    final target = user ?? _auth.currentUser;
    if (target == null) return false;
    final token = await target.getIdTokenResult();
    return token.claims?['platformAdmin'] == true;
  }

  // ---- 로그인 ----

  Future<void> signInWithId(String loginId, String password) => _guard(
    () async {
      final id = LoginId.normalize(loginId);
      const wrong = AppException('ID 또는 비밀번호가 올바르지 않습니다.');
      var email = LoginId.aliasEmail(id);
      if (!LoginId.isReserved(id)) {
        final snap = await _db.collection('loginIds').doc(id).get();
        if (!snap.exists) throw wrong;
        // 예전 계정만 실제 이메일이 남아 있다.
        email = snap.data()!['email'] as String? ?? email;
      }
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      activity?.log(ActivityType.login);
    },
  );

  Future<void> signInWithGoogle() => _guard(() async {
    final provider = GoogleAuthProvider();
    if (kIsWeb) {
      await _auth.signInWithPopup(provider);
    } else {
      await _auth.signInWithProvider(provider);
    }
    activity?.log(ActivityType.login, summary: 'Google');
  });

  /// 로그아웃. 로그아웃하면 기록을 쓸 수 없으므로 기록을 먼저 남긴다 (오래 기다리지는 않는다).
  Future<void> signOut() async {
    await activity?.record(ActivityType.logout);
    await _auth.signOut();
  }

  /// 아이디/비밀번호로 만든 계정인가 (구글 등 소셜 로그인 계정은 비밀번호가 없다).
  bool get hasPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') ??
      false;

  /// 비밀번호를 바꾼다. 현재 비밀번호로 다시 확인한 뒤 바꾼다.
  Future<void> changePassword(String current, String next) async {
    final user = _auth.currentUser;
    if (user == null || !hasPassword) {
      throw const AppException('아이디로 만든 계정만 비밀번호를 바꿀 수 있어요.');
    }
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: current),
      );
      await user.updatePassword(next);
      activity?.log(ActivityType.passwordChange);
    } on FirebaseAuthException catch (e) {
      throw switch (e.code) {
        'invalid-credential' ||
        'wrong-password' => const AppException('현재 비밀번호가 올바르지 않습니다.'),
        _ => AppException(_message(e)),
      };
    }
  }

  /// 앱 탈퇴: 비밀번호로 다시 확인한 뒤, 속한 교회에서 모두 나가고 프로필에 탈퇴 표시를 남기고 로그인 계정만 없앤다.
  /// 프로필 · 아이디 기록은 지우지 않는다.
  /// 교회 관리자인 교회가 있으면 먼저 관리자를 넘겨야 한다.
  Future<void> deleteAccount(String password) async {
    final user = _auth.currentUser;
    if (user == null || !hasPassword) {
      throw const AppException('아이디로 만든 계정만 탈퇴할 수 있어요.');
    }
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } on FirebaseAuthException catch (e) {
      throw switch (e.code) {
        'invalid-credential' ||
        'wrong-password' => const AppException('비밀번호가 올바르지 않습니다.'),
        _ => AppException(_message(e)),
      };
    }
    final mine = await _db
        .collectionGroup('members')
        .where('uid', isEqualTo: user.uid)
        .get();
    final active = mine.docs.where((d) => d.data()['status'] != 'removed');
    if (active.any((d) => d.data()['role'] == 'admin')) {
      throw const AppException('교회 관리자인 교회가 있어요. 관리자를 넘긴 뒤 탈퇴해 주세요.');
    }
    // 탈퇴 표시를 쓰면 세션이 "탈퇴한 계정"으로 보고 바로 로그아웃하는데, 그러면 아래의 기록과 계정 삭제가
    // 로그아웃된 뒤에 실행되어 실패할 수 있다. 우리가 지우는 중이면 세션이 로그아웃하지 않게 표시해 둔다.
    _deleting = true;
    try {
      for (final d in active) {
        await d.reference.update({
          'status': 'removed',
          'removedAt': FieldValue.serverTimestamp(),
          'removedBy': user.uid,
        });
        // 사람 목록에서도 빠지게 한다.
        final churchId = d.reference.parent.parent?.id;
        if (churchId != null) {
          await mirrorPersonCard(FirestorePaths(_db), churchId, d.id);
        }
      }
      await _db.collection('users').doc(user.uid).update({
        'withdrawn': true,
        'withdrawnAt': FieldValue.serverTimestamp(),
      });
      await activity?.record(ActivityType.accountDelete);
      await user.delete();
    } finally {
      _deleting = false;
    }
  }

  bool _deleting = false;

  /// 내가 앱 탈퇴를 진행하는 중인가 (탈퇴 표시가 써지는 동안 세션이 먼저 로그아웃하지 않게 한다).
  bool get deleting => _deleting;

  /// 표시 이름을 바꾼다.
  Future<void> updateDisplayName(String name) async {
    final user = _auth.currentUser!;
    await user.updateDisplayName(name);
    await user.reload();
  }

  // ---- 가입 ----

  /// ID로 가입한다. 계정을 만들고, ID 조회 문서와 회원 프로필을 저장한다. 이메일은 받지 않는다.
  Future<void> signUp(SignUpData data) async {
    final id = LoginId.normalize(data.loginId);
    final idProblem = LoginId.validate(id);
    if (idProblem != null) throw AppException(idProblem);
    if (!data.consentThirdParty) {
      throw const AppException('개인정보 제3자 제공에 동의해야 가입할 수 있어요.');
    }

    const taken = AppException('이미 사용 중이거나 사용할 수 없는 ID입니다.');
    if ((await _db.collection('loginIds').doc(id).get()).exists) throw taken;

    final User user;
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: LoginId.aliasEmail(id),
        password: data.password,
      );
      user = cred.user!;
    } on FirebaseAuthException catch (e) {
      if (e.code == "email-already-in-use") throw taken;
      throw AppException(_message(e));
    }

    try {
      await user.updateDisplayName(data.name.trim());
      final batch = _db.batch();
      batch.set(_db.collection('loginIds').doc(id), {'uid': user.uid});
      batch.set(_db.collection('users').doc(user.uid), {
        'loginId': id,
        'name': data.name.trim(),
        'phone': data.phone.trim(),
        // 기본 프로필 일러스트를 무작위로 정한다 (내 정보에서 바꾼다).
        'photoUrl': DefaultAvatars.random(),
        'consentThirdParty': true,
        'consentAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      activity?.log(ActivityType.signUp);
    } on FirebaseException catch (e) {
      // 동시에 같은 ID로 가입했거나 저장에 실패했다. 만든 계정을 되돌린다.
      await user.delete().catchError((_) {});
      if (e.code == 'permission-denied') throw taken;
      rethrow;
    }
  }

  /// Firebase 오류를 사용자에게 보여줄 한글 메시지로 바꾼다.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e));
    }
  }

  String _message(FirebaseAuthException e) => switch (e.code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'ID 또는 비밀번호가 올바르지 않습니다.',
    'weak-password' => '비밀번호는 6자 이상이어야 합니다.',
    'too-many-requests' => '요청이 너무 많아요. 잠시 후 다시 시도해 주세요.',
    'popup-closed-by-user' ||
    'canceled' ||
    'cancelled-popup-request' => '로그인이 취소되었습니다.',
    _ => e.message ?? e.code,
  };
}
