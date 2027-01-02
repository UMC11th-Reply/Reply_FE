/// 리뷰 상황. 이름은 서버 코드와 같다.
enum ReviewSituation {
  praise('칭찬'),
  complaint('불만'),
  severe('심각한 불만'),
  request('요구'),
  malicious('악성');

  const ReviewSituation(this.label);
  final String label;
}

/// 불만 리뷰의 원인. 이름은 서버 코드와 같다.
enum ReviewCause {
  taste('맛'),
  quantity('양'),
  packaging('포장'),
  delivery('배달'),
  delay('대기 지연'),
  missing('누락/오배송'),
  hygiene('위생'),
  price('가격'),
  service('응대');

  const ReviewCause(this.label);
  final String label;
}

/// 히스토리 필터. 불만은 심각한 불만과 악성까지 함께 찾는다.
enum ReplyFilter {
  urgent('긴급'),
  praise('칭찬', {ReviewSituation.praise}),
  request('요구', {ReviewSituation.request}),
  complaint('불만', {
    ReviewSituation.complaint,
    ReviewSituation.severe,
    ReviewSituation.malicious,
  });

  const ReplyFilter(this.label, [this.situations = const {}]);
  final String label;

  /// 긴급은 상황과 별개인 표시라 비어 있다.
  final Set<ReviewSituation> situations;
}

class ReplyRecord {
  const ReplyRecord({
    required this.id,
    required this.reply,
    required this.createdAt,
    this.review,
    this.situation,
    this.causes = const [],
    this.urgent = false,
    this.rating,
  });

  final String id;

  /// 리뷰 없이 다듬은 답글이면 [situation]과 함께 null이다.
  final String? review;
  final String reply;
  final DateTime createdAt;
  final ReviewSituation? situation;
  final List<ReviewCause> causes;
  final bool urgent;
  final int? rating;
}

/// 시작하는 날과 끝나는 날을 모두 포함한다.
typedef ReplyPeriod = ({DateTime start, DateTime end});

class ReplyQuery {
  const ReplyQuery({
    this.keyword = '',
    this.filters = const {},
    this.cause,
    this.period,
  });
  final String keyword;
  final Set<ReplyFilter> filters;
  final ReviewCause? cause;
  final ReplyPeriod? period;
  bool get isUnrestricted =>
      keyword.isEmpty && filters.isEmpty && cause == null && period == null;
}

/// 나눠 받는 답글 목록. 최신순이다.
class ReplyPage {
  const ReplyPage({
    required this.items,
    required this.totalCount,
    this.nextCursor,
    this.causeCounts = const {},
  });

  final List<ReplyRecord> items;

  /// 아직 받지 않은 답글까지 센 건수.
  final int totalCount;

  /// 이어서 받을 때 넘기는 값. 마지막이면 null이다.
  final String? nextCursor;

  /// 불만 답글의 원인별 건수. 필터와 원인을 골라도 바뀌지 않는다.
  final Map<ReviewCause, int> causeCounts;

  ReplyPage append(ReplyPage next) => ReplyPage(
    items: [...items, ...next.items],
    totalCount: totalCount,
    nextCursor: next.nextCursor,
    causeCounts: causeCounts,
  );

  /// 지운 답글을 목록과 건수에서 뺀다.
  ReplyPage without(String id) {
    final index = items.indexWhere((record) => record.id == id);
    if (index == -1) return this;
    final removed = items[index];
    final counted = ReplyFilter.complaint.situations.contains(removed.situation)
        ? removed.causes
        : const <ReviewCause>[];
    return ReplyPage(
      items: [...items]..removeAt(index),
      totalCount: totalCount - 1,
      nextCursor: nextCursor,
      causeCounts: {
        for (final MapEntry(:key, :value) in causeCounts.entries)
          key: counted.contains(key) ? value - 1 : value,
      }..removeWhere((_, count) => count == 0),
    );
  }
}
