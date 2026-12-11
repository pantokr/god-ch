import 'package:cloud_firestore/cloud_firestore.dart';

import '../firestore_codec.dart';

/// 공지 본문의 한 덩어리: 글 또는 이미지. 본문은 이 덩어리들을 순서대로 이어 보여 준다.
/// 저장 모양은 `{'text': 글}` 또는 `{'image': 주소}`다.
class NoticeBlock {
  const NoticeBlock.text(String this.text) : imageUrl = null;
  const NoticeBlock.image(String this.imageUrl) : text = null;

  final String? text;
  final String? imageUrl;

  bool get isImage => imageUrl != null;

  static NoticeBlock? fromMap(Object? m) {
    if (m is! Map) return null;
    final image = m['image'];
    if (image is String && image.isNotEmpty) return NoticeBlock.image(image);
    final text = m['text'];
    if (text is String) return NoticeBlock.text(text);
    return null;
  }

  Map<String, String> toMap() =>
      isImage ? {'image': imageUrl!} : {'text': text ?? ''};

  @override
  bool operator ==(Object other) =>
      other is NoticeBlock && other.text == text && other.imageUrl == imageUrl;

  @override
  int get hashCode => Object.hash(text, imageUrl);
}

/// 모임 일정 화면의 검색 필드 아래에 보이는 공지사항 (`churches/{id}/notices`).
/// 일정 관리(전체) 권한이 있는 사람이 왼쪽 메뉴의 공지사항 관리에서 쓰고, 보일지는 모임 일정 설정의
/// `showNotices`가 정한다. 길이 제한은 `firestore.rules`의 notices 규칙과 같다.
class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.blocks,
    required this.authorId,
    required this.authorName,
    this.imageUrl = '',
    this.published = true,
    this.createdAt,
    this.updatedAt,
  });

  static const maxTitle = 40;

  /// 글 한 덩어리의 길이.
  static const maxText = 5000;

  /// 본문 덩어리(글 + 이미지) 수.
  static const maxBlocks = 60;

  /// 이미지 수.
  static const maxImages = 20;

  final String id;
  final String title;
  final List<NoticeBlock> blocks;
  final String authorId;
  final String authorName;

  /// 썸네일 주소 (Storage). 없으면 빈 글자.
  final String imageUrl;

  /// 게시 상태: 게시된 공지만 교인에게 보인다. 공지사항 관리에서 글마다 정한다.
  final bool published;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// 본문의 글만 이어 붙인 것 (미리보기 · 검색).
  String get plainText => [
    for (final b in blocks)
      if (!b.isImage && b.text!.trim().isNotEmpty) b.text!.trim(),
  ].join('\n');

  bool get hasImage => blocks.any((b) => b.isImage);

  /// 본문 이미지 주소들 (순서대로).
  List<String> get bodyImages => [
    for (final b in blocks)
      if (b.isImage) b.imageUrl!,
  ];

  /// 배너 · 목록에 쓰는 대표 이미지: 썸네일, 없으면 본문의 첫 이미지. 둘 다 없으면 빈 글자.
  String get coverUrl => imageUrl.isNotEmpty
      ? imageUrl
      : (bodyImages.isEmpty ? '' : bodyImages.first);

  /// 넘겨 보기(이미지 뷰어)에 쓰는 모든 이미지: 썸네일 다음에 본문 이미지 (같은 주소는 한 번만).
  List<String> get allImages =>
      {if (imageUrl.isNotEmpty) imageUrl, ...bodyImages}.toList();

  factory Notice.fromDoc(DocumentSnapshot<Json> doc) {
    final d = doc.data() ?? const {};
    final raw = d['blocks'];
    return Notice(
      id: doc.id,
      title: d['title'] as String? ?? '',
      blocks: [
        if (raw is List)
          for (final b in raw) ?NoticeBlock.fromMap(b),
      ],
      authorId: d['authorId'] as String? ?? '',
      authorName: d['authorName'] as String? ?? '',
      imageUrl: d['imageUrl'] as String? ?? '',
      published: d['published'] != false,
      createdAt: toDate(d['createdAt']),
      updatedAt: toDate(d['updatedAt']),
    );
  }
}
