import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../data/models/meeting.dart';
import '../../home/view/content_widgets.dart';
import '../../../core/image_ratio.dart';

/// 모임 썸네일의 가로:세로 비. 목록 카드에 실제로 게시되는 비율이고, 모임 만들기의 미리보기도 같은 비율이다.
const meetingThumbRatio = ImageRatio.cover;

/// 모임 썸네일: 올린 이미지, 없으면 Storage의 임시 이미지, 그것도 없으면 빈 면.
class MeetingThumb extends StatelessWidget {
  const MeetingThumb(this.meeting, {super.key});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    if (meeting.imageUrl.isNotEmpty) return ContentImage(meeting.imageUrl);
    return FutureBuilder<String?>(
      future: AppScope.read(context).meetings.exampleUrl(meeting.id),
      builder: (context, snap) => ContentImage(snap.data),
    );
  }
}

/// 모임 날짜 글자: "11월 6일 금요일 19:30".
String meetingWhen(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.month}월 ${d.day}일 ${'월화수목금토일'[d.weekday - 1]}요일 '
      '${two(d.hour)}:${two(d.minute)}';
}

/// 모임 일시 글자. 기간이면 "11월 6일 금요일 19:30 ~ 11월 8일 일요일 12:00",
/// 같은 날 안의 기간이면 "11월 6일 금요일 19:30 ~ 21:00"이다.
/// [twoLines]이면 "~" 뒤에서 줄을 바꿔 끝 일시를 다음 줄에 쓴다 (모임 상세).
String meetingWhenOf(Meeting m, {bool twoLines = false}) {
  final end = m.endDate;
  if (end == null) return meetingWhen(m.date);
  String two(int n) => n.toString().padLeft(2, '0');
  final s = m.date;
  final sameDay =
      s.year == end.year && s.month == end.month && s.day == end.day;
  return '${meetingWhen(s)} ~${twoLines ? '\n' : ' '}'
      '${sameDay ? '${two(end.hour)}:${two(end.minute)}' : meetingWhen(end)}';
}

/// 카드의 날짜: "11/06".
String meetingDay(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.month)}/${two(d.day)}';
}

/// 남은 날 표시: "D-5", 오늘은 "D-day". 이미 지난 모임은 null (남은 자리 배지가 "종료"를 알린다).
String? meetingDDay(DateTime d, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (days < 0) return null;
  return days == 0 ? 'D-day' : 'D-$days';
}

/// 카드의 시각: "19:30".
String meetingTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)}';
}

/// 격자 카드의 일시: "12/14(토) 06:30".
String meetingCardWhen(DateTime d) =>
    '${meetingDay(d)}(${'월화수목금토일'[d.weekday - 1]}) ${meetingTime(d)}';

/// 여러 날에 걸친 기간 모임의 날 수 (시작일과 끝일 포함). 하루 모임 · 같은 날 안의 기간이면 null.
int? meetingSpanDays(Meeting m) {
  final end = m.endDate;
  if (end == null) return null;
  final s = m.date;
  final days =
      DateTime(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime(s.year, s.month, s.day)).inDays +
      1;
  return days > 1 ? days : null;
}

/// 목록 카드의 일시. 하루 모임은 "12/14(토) 06:30", 같은 날 안의 기간은 "12/14(토) 06:30~09:00",
/// 여러 날 기간은 "12/14(토) ~ 12/16(월)". [short]이면 요일을 뺀다.
String meetingCardSpan(Meeting m, {bool short = false}) {
  String day(DateTime d) =>
      short ? meetingDay(d) : '${meetingDay(d)}(${'월화수목금토일'[d.weekday - 1]})';
  final end = m.endDate;
  if (end == null) return '${day(m.date)} ${meetingTime(m.date)}';
  if (meetingSpanDays(m) == null) {
    return '${day(m.date)} ${meetingTime(m.date)}~${meetingTime(end)}';
  }
  return '${day(m.date)} ~ ${day(end)}';
}

/// 모임까지 7일 이내(오늘 포함)인가. D-day 글자를 붉게 보이는 기준이다. 지난 모임은 false.
bool meetingDDayNear(DateTime d, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  return days >= 0 && days <= 7;
}

/// 카드에 쓰는 짧은 줄: "11/06 19:30". D-N은 남은 자리 배지 옆에 따로 보인다.
String meetingDayTime(DateTime d) => '${meetingDay(d)} ${meetingTime(d)}';

String meetingLine(DateTime d, String place) {
  final day = meetingDay(d);
  return place.isEmpty ? day : '$day $place';
}

/// 회비 표시: "무료" 또는 "12,000원".
String meetingFee(Meeting m) => m.isFree
    ? '무료'
    : '${m.fee.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}원';
