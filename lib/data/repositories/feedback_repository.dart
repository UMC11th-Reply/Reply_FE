import '../../domain/models/feedback.dart';

abstract interface class FeedbackRepository {
  /// 내가 보낸 문의를 최신순으로 모두 준다. 내용과 답변은 [detail]에만 있다.
  Future<List<FeedbackEntry>> list();

  Future<FeedbackEntry> detail(String id);

  /// 같은 내용을 다시 보낼 때 [requestId]도 같으면 한 번만 접수된다.
  Future<void> submit(FeedbackDraft draft, {required String requestId});
}
