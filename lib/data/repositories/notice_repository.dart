import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/store_notice.dart';
import '../clock.dart';

abstract interface class NoticeRepository {
  Future<NoticeBoard> fetch();
  Future<void> save(NoticeBoard board);
}

/// 서버 연동 전까지 쓰는 목데이터. 앱을 실행하는 동안에만 값을 기억한다.
class MockNoticeRepository implements NoticeRepository {
  MockNoticeRepository(DateTime now) : _board = _sample(now);

  NoticeBoard _board;

  // 언제 실행해도 지난 공지가 되지 않게 오늘을 기준으로 날짜를 만든다.
  static NoticeBoard _sample(DateTime now) {
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final dayOff = DateTime(now.year, now.month + 1, 2);
    return NoticeBoard(
      modifiedAt: DateTime(now.year, now.month, now.day - 2),
      notices: [
        const StoreNotice(
          id: 'sample-1',
          content: '단체 주문은 하루 전에 전화로 말씀해 주세요.',
          isPinned: true,
        ),
        StoreNotice(
          id: 'sample-2',
          content: '${now.month}월 한 달간 음료 주문 시 쿠키를 드려요.',
          endDate: monthEnd,
        ),
        StoreNotice(
          id: 'sample-3',
          content: '${dayOff.month}월 2일은 가게 정비로 하루 쉬어요.',
          endDate: dayOff,
        ),
      ],
    );
  }

  @override
  Future<NoticeBoard> fetch() async => _board;

  @override
  Future<void> save(NoticeBoard board) async => _board = board;
}

final noticeRepositoryProvider = Provider<NoticeRepository>(
  (ref) => MockNoticeRepository(ref.read(clockProvider)()),
);
