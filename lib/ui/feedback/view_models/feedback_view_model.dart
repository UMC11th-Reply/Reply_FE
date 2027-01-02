import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/api_feedback_repository.dart';
import '../../../data/repositories/feedback_repository.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/app_environment.dart';
import '../../../domain/models/feedback.dart';

final feedbackRepositoryProvider = Provider<FeedbackRepository>(
  (ref) => ApiFeedbackRepository(
    ref.watch(apiClientProvider),
    // 사진은 느린 통신에서도 끝까지 올라가도록 오래 기다린다.
    Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
      ),
    ),
    readAppEnvironment,
  ),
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
