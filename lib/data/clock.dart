import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 오늘 날짜가 필요한 곳에서 쓴다. 테스트에서는 고정한 날짜로 바꾼다.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
