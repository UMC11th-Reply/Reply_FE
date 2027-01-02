import 'package:reply/data/repositories/feedback_repository.dart';
import 'package:reply/domain/models/feedback.dart';

/// 보낸 문의를 기억하는 가짜 저장소.
class MockFeedbackRepository implements FeedbackRepository {
  MockFeedbackRepository({Iterable<FeedbackEntry>? initial})
    : _items = (initial ?? _samples()).toList();

  final List<FeedbackEntry> _items;
  static const _environment = (
    version: '0.1.0',
    device: 'iPhone 16 · iOS 18.6',
  );

  @override
  Future<List<FeedbackEntry>> list() async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return [..._items]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<FeedbackEntry> detail(String id) async =>
      _items.firstWhere((item) => item.id == id);

  @override
  Future<void> submit(FeedbackDraft draft, {required String requestId}) async {
    if (!draft.valid) throw const FormatException();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (_items.any((entry) => entry.id == requestId)) return;
    _items.add(
      FeedbackEntry(
        id: requestId,
        createdAt: DateTime.now(),
        draft: draft,
        environment: draft.type == FeedbackType.bug ? _environment : null,
        imageUrls: [
          for (var i = 0; i < draft.images.length; i++) 'https://test/$i.png',
        ],
      ),
    );
  }

  static List<FeedbackEntry> _samples() {
    final year = DateTime.now().year - (DateTime.now().month == 12 ? 0 : 1);
    return [
      FeedbackEntry(
        id: '1',
        createdAt: DateTime(year, 11, 12, 15, 20),
        status: FeedbackStatus.answered,
        draft: const FeedbackDraft(
          type: FeedbackType.inquiry,
          title: '광고로 받은 크레딧은 언제 사라지나요?',
          body: '이번 달에 광고를 몇 번 봐서 답글을 받았는데, 다음 달로 넘어가면 남은 게 없어지는지 궁금해요.',
        ),
        answer: (
          date: DateTime(year, 11, 13),
          text: '광고로 받은 답글은 매월 1일 0시에 무료 답글과 함께 초기화돼요. 남은 답글은 다음 달로 넘어가지 않아요. 더 궁금한 점이 있으면 언제든 문의해 주세요.',
        ),
      ),
      FeedbackEntry(
        id: '2',
        createdAt: DateTime(year, 11, 20, 10),
        draft: const FeedbackDraft(
          type: FeedbackType.bug,
          reproduction: Reproduction.yes,
          title: '별점이 처음으로 돌아가요',
          body: '키보드에서 별점을 고를 때 손가락을 떼면 별점이 처음으로 돌아가요.',
        ),
        environment: _environment,
      ),
      FeedbackEntry(
        id: '3',
        createdAt: DateTime(year, 11, 3, 11),
        status: FeedbackStatus.applied,
        draft: const FeedbackDraft(
          type: FeedbackType.suggestion,
          title: '리뷰 앱으로 바로 가는 버튼',
          body: '리뷰 앱 답글 화면으로 바로 가는 버튼이 있으면 좋겠어요.',
        ),
      ),
    ];
  }
}
