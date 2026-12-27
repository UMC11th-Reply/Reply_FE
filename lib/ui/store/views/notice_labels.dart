import '../../../domain/models/store_notice.dart';

const noticeWeekdays = ['일', '월', '화', '수', '목', '금', '토'];

const noticeFullMessage = '공지는 $noticeMaxCount개까지 등록할 수 있어요';

/// 예) 2026년 11월 30일 (월)
String noticeFullDate(DateTime date) =>
    '${date.year}년 ${date.month}월 ${date.day}일 ${_weekday(date)}';

/// 올해가 아니면 연도를 함께 쓴다.
String noticeShortDate(DateTime date, DateTime today) =>
    '${date.year == today.year ? '' : '${date.year}년 '}'
    '${date.month}월 ${date.day}일';

/// 예) 11월 30일 (월)
String noticeFieldDate(DateTime date, DateTime today) =>
    '${noticeShortDate(date, today)} ${_weekday(date)}';

/// 예) 11월 1일 ~ 11월 30일
String noticeDateRange(DateTime start, DateTime end, DateTime today) =>
    '${noticeShortDate(start, today)} ~ ${noticeShortDate(end, today)}';

/// 예) 11.30(월)
String noticeSheetDate(DateTime date, DateTime today) =>
    '${date.year == today.year ? '' : '${date.year}.'}'
    '${date.month}.${date.day}${_weekday(date)}';

/// 시작하는 날과 끝나는 날을 모두 센 날수.
int noticeDayCount(DateTime start, DateTime end) =>
    DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
    1;

/// 고정한 공지는 기간이 없어 null이다.
String? noticePeriod(StoreNotice notice, DateTime today) =>
    switch ((notice.startDate, notice.endDate)) {
      (final start?, final end?) => noticeDateRange(start, end, today),
      _ => null,
    };

String _weekday(DateTime date) => '(${noticeWeekdays[date.weekday % 7]})';
