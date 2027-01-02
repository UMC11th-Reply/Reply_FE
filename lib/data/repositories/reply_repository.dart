import '../../domain/models/reply_record.dart';

abstract interface class ReplyRepository {
  /// 이어서 받으려면 앞에서 받은 [ReplyPage.nextCursor]를 [cursor]로 넘긴다.
  Future<ReplyPage> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int size = 20,
    String? cursor,
  });
  Future<ReplyRecord> fetchReply(String id);
  Future<void> deleteReply(String id);

  /// [period]가 없으면 모두 지운다.
  Future<void> deleteAllReplies({ReplyPeriod? period});
}

class ReplyNotFound implements Exception {
  const ReplyNotFound();
}
