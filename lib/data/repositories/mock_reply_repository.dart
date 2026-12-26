import '../../domain/models/reply_record.dart';
import 'reply_repository.dart';

class MockReplyRepository implements ReplyRepository {
  MockReplyRepository({List<ReplyRecord>? records})
    : _records = List.of(records ?? recentSamples(DateTime.now()))
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  final List<ReplyRecord> _records;

  @override
  Future<List<ReplyRecord>> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int? limit,
  }) async {
    final matches = _records.where((record) => _matches(record, query));
    return List.unmodifiable(limit == null ? matches : matches.take(limit));
  }

  // 목데이터에서만 검색어와 필터는 AND, 선택한 필터끼리는 OR로 가정한다.
  static bool _matches(ReplyRecord record, ReplyQuery query) {
    final word = query.keyword.toLowerCase();
    if (!record.review.toLowerCase().contains(word) &&
        !record.reply.toLowerCase().contains(word)) {
      return false;
    }
    return query.filters.isEmpty ||
        query.filters.any(
          (filter) => switch (filter) {
            ReplyFilter.urgent => record.urgent,
            ReplyFilter.taste ||
            ReplyFilter.hygiene => record.category == filter.label,
            _ => record.situation == filter,
          },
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
  Future<void> deleteAllReplies() async => _records.clear();

  static List<ReplyRecord> recentSamples(DateTime now) => [
    ReplyRecord(
      id: 'sample-1',
      createdAt: now.subtract(const Duration(hours: 2)),
      situation: ReplyFilter.praise,
      category: '맛',
      rating: 5,
      review: '라떼가 고소하고 쿠키도 바삭했어요!',
      reply: '고소한 라떼와 쿠키를 함께 즐겨 주셔서 감사해요. 다음에도 맛있게 준비할게요.',
    ),
    ReplyRecord(
      id: 'sample-2',
      createdAt: now.subtract(const Duration(days: 1)),
      situation: ReplyFilter.complaint,
      category: '포장',
      rating: 3,
      review: '케이크 한쪽이 눌려서 왔어요. 맛은 좋았지만 모양이 아쉬웠어요.',
      reply: '고객님, 케이크가 눌려서 도착해 죄송합니다. 다음부터는 상자 안에 받침을 추가하고 포장을 한 번 더 확인해서 보내드릴게요.',
    ),
    ReplyRecord(
      id: 'sample-3',
      createdAt: now.subtract(const Duration(days: 2)),
      situation: ReplyFilter.request,
      category: '음료',
      rating: 4,
      review: '아이스 음료는 얼음을 적게 받을 수 있나요?',
      reply: '네, 요청사항에 적어 주시면 얼음을 적게 넣어 드릴게요.',
    ),
    ReplyRecord(
      id: 'sample-4',
      createdAt: now.subtract(const Duration(days: 2, hours: 1)),
      situation: ReplyFilter.severe,
      urgent: true,
      category: '위생',
      rating: 1,
      review: '음료 뚜껑에 이물질이 묻어 있었어요.',
      reply: '불편을 드려 죄송합니다. 바로 확인하고 위생 점검을 강화하겠습니다.',
    ),
  ];
}
