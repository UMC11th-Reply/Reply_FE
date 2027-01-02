import 'dart:typed_data';

enum FeedbackType {
  inquiry('문의하기', '문의'),
  bug('버그 신고', '버그'),
  suggestion('기능 제안', '기능 제안'),
  awkward('답글이 어색해요', '답글이 어색해요'),
  praise('칭찬하기', '칭찬');

  const FeedbackType(this.label, this.shortLabel);
  final String label;
  final String shortLabel;
}

enum Reproduction {
  yes('네'),
  no('아니요'),
  unknown('모르겠어요');

  const Reproduction(this.label);
  final String label;
}

enum FeedbackReason {
  stiff('말투가 딱딱해요'),
  incorrect('내용이 틀려요'),
  long('너무 길어요'),
  missingStore('가게 정보가 빠졌어요'),
  other('기타');

  const FeedbackReason(this.label);
  final String label;
}

enum FeedbackStatus {
  received('접수됨'),
  answered('답변 완료'),
  applied('반영 완료');

  const FeedbackStatus(this.label);
  final String label;
}

class FeedbackDraft {
  const FeedbackDraft({
    required this.type,
    this.title = '',
    this.body = '',
    this.reason,
    this.reproduction,
    this.images = const [],
  });

  static const titleLimit = 40;
  static const bodyLimit = 2000;
  static const imageLimit = 3;
  final FeedbackType type;
  final String title;
  final String body;
  final FeedbackReason? reason;
  final Reproduction? reproduction;

  /// 올릴 사진(PNG).
  final List<Uint8List> images;

  /// 서버와 같이 유니코드 코드 포인트로 센다. 합쳐진 이모지는 여러 자다.
  static int lengthOf(String text) => text.runes.length;

  bool get valid {
    if (lengthOf(title) > titleLimit ||
        lengthOf(body) > bodyLimit ||
        images.length > imageLimit ||
        (type != FeedbackType.bug &&
            (images.isNotEmpty || reproduction != null)) ||
        (type != FeedbackType.awkward && reason != null)) {
      return false;
    }
    final written = title.trim().isNotEmpty && body.trim().isNotEmpty;
    return switch (type) {
      FeedbackType.awkward => reason != null,
      FeedbackType.bug => reproduction != null && written,
      _ => written,
    };
  }

  /// 제목 없이 보낸 '답글이 어색해요'는 고른 사유로 보여 준다.
  String get summary =>
      title.trim().isNotEmpty ? title.trim() : reason?.label ?? type.label;
}

class FeedbackEntry {
  const FeedbackEntry({
    required this.id,
    required this.createdAt,
    required this.draft,
    this.status = FeedbackStatus.received,
    this.answer,
    this.environment,
    this.imageUrls = const [],
  });
  final String id;
  final DateTime createdAt;
  final FeedbackDraft draft;
  final FeedbackStatus status;
  final ({String text, DateTime date})? answer;
  final ({String version, String device})? environment;

  /// 첨부한 사진을 볼 수 있는 주소. 받은 뒤 10분이 지나면 열리지 않는다.
  final List<String> imageUrls;
}
