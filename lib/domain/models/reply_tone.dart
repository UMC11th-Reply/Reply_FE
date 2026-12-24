enum ReplyTone {
  friendly('친근함', '편안한 존댓말에 이모티콘 살짝', '맛있게 드셔 주셔서 감사해요 :) 다음에도 바삭하게 준비해 둘게요!'),
  polite('정중함', '격식 있는 존댓말, 이모티콘 없이', '소중한 리뷰 남겨 주셔서 감사합니다. 앞으로도 정성껏 준비하겠습니다.'),
  simple('담백함', '짧고 군더더기 없이', '맛있게 드셨다니 다행이에요. 또 찾아 주세요.'),
  cheerful('유쾌함', '밝은 말투에 이모지 한두 개', '바삭함 알아봐 주셨군요! 다음에도 바삭바삭 준비해 둘게요 ><'),
  personal('내 말투', '과거 답글로 학습한 말투', '크로플 맛있게 드셔 주셔서 감사해요 :) 또 들러 주세요!');

  const ReplyTone(this.title, this.description, this.example);
  final String title, description, example;
}
