import 'dart:typed_data';

import 'package:flutter/widgets.dart';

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
  // 목 저장소에서는 선택한 사진의 축소 미리보기만 메모리에 유지한다.
  final List<Uint8List> images;

  bool get valid {
    if (title.characters.length > titleLimit ||
        body.characters.length > bodyLimit ||
        images.length > imageLimit ||
        (type != FeedbackType.bug &&
            (images.isNotEmpty || reproduction != null)) ||
        (type != FeedbackType.awkward && reason != null)) {
      return false;
    }
    final hasBody = body.trim().isNotEmpty;
    return switch (type) {
      FeedbackType.inquiry => title.trim().isNotEmpty && hasBody,
      FeedbackType.bug => reproduction != null && hasBody,
      FeedbackType.awkward => reason != null,
      FeedbackType.suggestion || FeedbackType.praise => hasBody,
    };
  }

  String get summary {
    if (title.trim().isNotEmpty) return title.trim();
    if (body.trim().isNotEmpty) {
      return body.trim().split(RegExp(r'[\r\n]')).first;
    }
    return reason?.label ?? type.label;
  }
}

class FeedbackEntry {
  const FeedbackEntry({
    required this.id,
    required this.createdAt,
    required this.draft,
    this.status = FeedbackStatus.received,
    this.answer,
    this.environment,
  });
  final String id;
  final DateTime createdAt;
  final FeedbackDraft draft;
  final FeedbackStatus status;
  final ({String text, DateTime date})? answer;
  final ({String version, String device})? environment;
}
