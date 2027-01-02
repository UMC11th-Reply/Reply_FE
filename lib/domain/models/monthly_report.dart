import 'reply_record.dart';

/// 리포트의 월 경계는 기기 시간대와 관계없이 한국 시간을 따른다.
DateTime toKoreaTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 9));

class YearMonth implements Comparable<YearMonth> {
  const YearMonth(this.year, this.month) : assert(month >= 1 && month <= 12);

  factory YearMonth.of(DateTime instant) {
    final korea = toKoreaTime(instant);
    return YearMonth(korea.year, korea.month);
  }

  /// `2026-11` 형식만 허용한다.
  static YearMonth? tryParse(String text) {
    final match = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])$').firstMatch(text);
    if (match == null) return null;
    return YearMonth(int.parse(match[1]!), int.parse(match[2]!));
  }

  final int year;
  final int month;

  YearMonth get previous =>
      month == 1 ? YearMonth(year - 1, 12) : YearMonth(year, month - 1);
  YearMonth get next =>
      month == 12 ? YearMonth(year + 1, 1) : YearMonth(year, month + 1);

  /// 한국 시간으로 이 달 1일 0시인 순간.
  DateTime get start =>
      DateTime.utc(year, month).subtract(const Duration(hours: 9));

  String get label => '$year년 $month월';

  @override
  int compareTo(YearMonth other) =>
      (year * 12 + month).compareTo(other.year * 12 + other.month);

  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
}

/// 이름은 서버 코드와 같다. 순서와 표시 이름은 시안(13:13252)을 따른다.
enum ReportSituation {
  praise('칭찬'),
  complaint('부분 불만'),
  request('요구'),
  severe('심각한 불만'),
  malicious('악성');

  const ReportSituation(this.label);
  final String label;
}

class PublishedReport {
  const PublishedReport({
    required this.month,
    required this.publishedAt,
    required this.isNew,
  });
  final YearMonth month;
  final DateTime publishedAt;

  /// 아직 읽지 않았다.
  final bool isNew;
}

class ReportCounts {
  const ReportCounts({
    required this.total,
    required this.praise,
    required this.needsCheck,
  });
  final int total;
  final int praise;
  final int needsCheck;
}

class ReportIssue {
  const ReportIssue({
    required this.cause,
    required this.count,
    this.previousCount,
  });
  final ReviewCause cause;
  final int count;

  /// 지난달 자료가 없으면 null, 자료는 있지만 언급이 없으면 0이다.
  final int? previousCount;
}

class ReportImprovement {
  const ReportImprovement({
    required this.headline,
    required this.evidence,
    required this.suggestedNotice,
  });
  final String headline;
  final String evidence;
  final String suggestedNotice;
}

class MenuReaction {
  const MenuReaction({
    required this.menu,
    required this.good,
    required this.bad,
  });
  final String menu;
  final int good;
  final int bad;
}

class PraiseQuote {
  const PraiseQuote({
    required this.replyId,
    required this.review,
    required this.createdAt,
    this.rating,
  });
  final String replyId;
  final String review;
  final DateTime createdAt;
  final int? rating;
}

class ReportRequest {
  const ReportRequest({required this.label, required this.count});
  final String label;
  final int count;
}

class MonthlyReport {
  const MonthlyReport({
    required this.month,
    required this.counts,
    required this.situations,
    this.summary,
    this.previousCounts,
    this.topIssues = const [],
    this.improvement,
    this.menuReactions = const [],
    this.praiseQuotes = const [],
    this.requests = const [],
  });

  final YearMonth month;
  final ReportCounts counts;

  /// 지난달 자료가 없으면 null이다. 지난달 실적이 0건인 경우와 구분한다.
  final ReportCounts? previousCounts;
  final Map<ReportSituation, int> situations;

  /// AI 문구. 기록이 삭제되어 다시 만들어야 하면 null이다.
  final String? summary;
  final ReportImprovement? improvement;
  final List<ReportIssue> topIssues;
  final List<MenuReaction> menuReactions;
  final List<PraiseQuote> praiseQuotes;
  final List<ReportRequest> requests;
}
