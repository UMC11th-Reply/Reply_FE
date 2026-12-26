import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/feedback_repository.dart';
import '../../../domain/models/feedback.dart';

final feedbackRepositoryProvider = Provider<FeedbackRepository>(
  (ref) => MockFeedbackRepository(),
);

final feedbackListProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(feedbackRepositoryProvider).list(),
  retry: (_, _) => null,
);

final feedbackDetailProvider = FutureProvider.autoDispose
    .family<FeedbackEntry, String>(
      (ref, id) => ref.watch(feedbackRepositoryProvider).detail(id),
      retry: (_, _) => null,
    );

final feedbackSubmissionProvider = NotifierProvider<FeedbackSubmission, bool>(
  FeedbackSubmission.new,
);

class FeedbackSubmission extends Notifier<bool> {
  @override
  bool build() => false;

  Future<bool> send(FeedbackDraft draft, {required String requestId}) async {
    if (state || !draft.valid) return false;
    state = true;
    try {
      await ref
          .read(feedbackRepositoryProvider)
          .submit(draft, requestId: requestId);
      return true;
    } finally {
      if (ref.mounted) {
        state = false;
        // 저장 후 응답만 유실된 경우에도 뒤로 가면 실제 접수 건수를 보여 준다.
        ref.invalidate(feedbackListProvider);
      }
    }
  }
}
