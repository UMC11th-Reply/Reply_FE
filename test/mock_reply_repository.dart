import 'package:reply/data/repositories/reply_repository.dart';
import 'package:reply/domain/models/reply_record.dart';

/// 서버의 답글 API처럼 찾고 나눠 주는 가짜 저장소.
class MockReplyRepository implements ReplyRepository {
  MockReplyRepository({List<ReplyRecord>? records})
    : _records = List.of(records ?? recentSamples(DateTime.now()))
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  final List<ReplyRecord> _records;

  /// 남아 있는 전체 기록.
  List<ReplyRecord> get records => List.unmodifiable(_records);

  @override
  Future<ReplyPage> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int size = 20,
    String? cursor,
  }) async {
    final matches = _records
        .where((record) => _matches(record, query))
        .toList();
    // 서버와 같이 앞에서 준 답글을 지워도 이어지는 자리가 밀리지 않는다.
    final after = cursor == null ? null : DateTime.parse(cursor);
    final rest = [
      for (final record in matches)
        if (after == null || record.createdAt.isBefore(after)) record,
    ];
    final items = rest.take(size).toList();
    return ReplyPage(
      items: items,
      totalCount: matches.length,
      nextCursor: items.length < rest.length
          ? items.last.createdAt.toIso8601String()
          : null,
      causeCounts: _causeCounts(
        ReplyQuery(
          keyword: query.keyword,
          filters: const {ReplyFilter.complaint},
          period: query.period,
        ),
      ),
    );
  }

  /// 서버와 같이 조건끼리는 모두 맞아야 하고, 필터끼리는 하나만 맞으면 된다.
  static bool _matches(ReplyRecord record, ReplyQuery query) {
    final word = query.keyword.toLowerCase();
    final text = '${record.review ?? ''}\n${record.reply}'.toLowerCase();
    final date = record.createdAt.toLocal();
    final day = DateTime(date.year, date.month, date.day);
    return text.contains(word) &&
        (query.filters.isEmpty ||
            query.filters.any(
              (filter) => filter == ReplyFilter.urgent
                  ? record.urgent
                  : filter.situations.contains(record.situation),
            )) &&
        (query.cause == null || record.causes.contains(query.cause)) &&
        switch (query.period) {
          (:final start, :final end) =>
            !day.isBefore(start) && !day.isAfter(end),
          null => true,
        };
  }

  Map<ReviewCause, int> _causeCounts(ReplyQuery complaints) {
    final counts = <ReviewCause, int>{};
    for (final record in _records.where((item) => _matches(item, complaints))) {
      for (final cause in record.causes) {
        counts[cause] = (counts[cause] ?? 0) + 1;
      }
    }
    return Map.fromEntries(
      counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)),
    );
  }

  @override
  Future<ReplyRecord> fetchReply(String id) async => _records.firstWhere(
    (record) => record.id == id,
    orElse: () => throw const ReplyNotFound(),
  );

  @override
  Future<void> deleteReply(String id) async {
    final index = _records.indexWhere((record) => record.id == id);
    if (index == -1) throw const ReplyNotFound();
    _records.removeAt(index);
  }

  @override
  Future<void> deleteAllReplies({ReplyPeriod? period}) async => _records
      .removeWhere((record) => _matches(record, ReplyQuery(period: period)));

  static List<ReplyRecord> recentSamples(DateTime now) => [
    ReplyRecord(
      id: 'sample-1',
      createdAt: now.subtract(const Duration(hours: 2)),
      situation: ReviewSituation.praise,
      rating: 5,
      review: '라떼가 고소하고 쿠키도 바삭했어요!',
      reply: '고소한 라떼와 쿠키를 함께 즐겨 주셔서 감사해요. 다음에도 맛있게 준비할게요.',
    ),
    ReplyRecord(
      id: 'sample-2',
      createdAt: now.subtract(const Duration(days: 1)),
      situation: ReviewSituation.complaint,
      causes: const [ReviewCause.packaging],
      rating: 3,
      review: '케이크 한쪽이 눌려서 왔어요. 맛은 좋았지만 모양이 아쉬웠어요.',
      reply: '고객님, 케이크가 눌려서 도착해 죄송합니다. 다음부터는 상자 안에 받침을 추가하고 포장을 한 번 더 확인해서 보내드릴게요.',
    ),
    ReplyRecord(
      id: 'sample-3',
      createdAt: now.subtract(const Duration(days: 2)),
      situation: ReviewSituation.request,
      rating: 4,
      review: '아이스 음료는 얼음을 적게 받을 수 있나요?',
      reply: '네, 요청사항에 적어 주시면 얼음을 적게 넣어 드릴게요.',
    ),
    ReplyRecord(
      id: 'sample-4',
      createdAt: now.subtract(const Duration(days: 2, hours: 1)),
      situation: ReviewSituation.severe,
      causes: const [ReviewCause.hygiene],
      urgent: true,
      rating: 1,
      review: '음료 뚜껑에 이물질이 묻어 있었어요.',
      reply: '불편을 드려 죄송합니다. 바로 확인하고 위생 점검을 강화하겠습니다.',
    ),
  ];
}
