import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/store_notice.dart';
import '../services/api_client.dart';
import 'api_notice_repository.dart';

abstract interface class NoticeRepository {
  Future<NoticeBoard> fetch();

  /// 답글에 공지를 넣을지 바꾼다.
  Future<void> setEnabled(bool isEnabled);

  /// 번호는 서버가 정한다. 번호를 받은 공지를 돌려준다.
  Future<StoreNotice> add(StoreNotice notice);
  Future<void> update(StoreNotice notice);
  Future<void> remove(int id);

  /// [ids]는 끝난 공지까지 모두 새 순서대로 적은 번호다.
  Future<void> reorder(List<int> ids);
}

/// 다른 기기에서 공지를 바꾸는 등 서버의 공지가 화면과 달라 저장하지 못했을 수 있다.
class NoticeBoardOutdated implements Exception {
  const NoticeBoardOutdated();
}

final noticeRepositoryProvider = Provider<NoticeRepository>(
  (ref) => ApiNoticeRepository(ref.watch(apiClientProvider)),
);
