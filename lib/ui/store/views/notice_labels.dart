import '../../../domain/models/store_notice.dart';

const noticeWeekdays = ['일', '월', '화', '수', '목', '금', '토'];

/// 예) 2026년 11월 30일 (월)
String noticeFullDate(DateTime date) =>
    '${date.year}년 ${date.month}월 ${date.day}일 '
    '(${noticeWeekdays[date.weekday % 7]})';

/// 올해가 아니면 연도를 함께 쓴다.
String noticeShortDate(DateTime date, DateTime today) =>
    '${date.year == today.year ? '' : '${date.year}년 '}'
    '${date.month}월 ${date.day}일';

String noticePeriod(StoreNotice notice, DateTime today) {
  final endDate = notice.endDate;
  if (endDate == null) return '계속 노출';
  final date = noticeShortDate(endDate, today);
  return notice.isExpired(today) ? '$date에 끝났어요' : '$date까지';
}
