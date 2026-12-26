import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../clock.dart';
import 'sample_replies.dart';

export '../clock.dart' show clockProvider;

/// 답글과 리포트 저장소가 같은 원본을 쓰도록 한 번만 만든다.
final sampleRepliesProvider = Provider(
  (ref) => SampleReplies(ref.watch(clockProvider)()),
);
