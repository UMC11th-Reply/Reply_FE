abstract interface class ToneRepository {
  List<String> get acceptedReplies;
}

class MockToneRepository implements ToneRepository {
  const MockToneRepository();

  @override
  List<String> get acceptedReplies => const [
    '맛있게 드셔 주셔서 감사해요 :)',
    '또 들러 주세요! 늘 같은 맛으로 준비할게요',
    '소중한 리뷰 감사합니다~ 다음에도 바삭하게!',
  ];
}
