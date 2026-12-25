import '../../domain/models/reply_record.dart';

abstract interface class ReplyRepository {
  Future<List<ReplyRecord>> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int? limit,
  });
  Future<ReplyRecord> fetchReply(String id);
  Future<void> deleteReply(String id);
  Future<void> deleteAllReplies();
}

class ReplyNotFound implements Exception {
  const ReplyNotFound();
}
