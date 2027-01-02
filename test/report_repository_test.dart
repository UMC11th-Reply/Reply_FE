import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/repositories/api_report_repository.dart';
import 'package:reply/data/repositories/report_repository.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/domain/models/reply_record.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';

import 'fake_api.dart';
import 'report_support.dart';

const _november = {
  'yearMonth': '2026-11',
  'summary': '라떼 칭찬이 많았어요.',
  'counts': {'total': 38, 'praise': 24, 'needsCheck': 14},
  'previousCounts': {'total': 32, 'praise': 20, 'needsCheck': 12},
  'situations': [
    {'situation': 'PRAISE', 'count': 24},
    {'situation': 'SEVERE', 'count': 2},
    {'situation': 'NEW_SITUATION', 'count': 1},
  ],
  'topIssues': [
    {'cause': 'PACKAGING', 'count': 5, 'previousCount': 3},
    {'cause': 'NEW_CAUSE', 'count': 4, 'previousCount': 4},
    {'cause': 'QUANTITY', 'count': 3, 'previousCount': 0},
  ],
  'improvement': {
    'headline': '포장 이야기가 늘었어요.',
    'evidence': '음료가 샜다는 리뷰가 많았어요.',
    'suggestedNotice': '음료는 한 번 더 밀봉해서 보내 드려요.',
  },
  'menuReactions': [
    {'menu': '라떼', 'good': 9, 'bad': 1},
  ],
  'praiseQuotes': [
    {
      'replyId': 7,
      'review': '라떼가 진해요!',
      'rating': null,
      'createdAt': '2026-11-26T12:00:00+09:00',
    },
  ],
  'requests': [
    {'label': '얼음 적게', 'count': 3},
  ],
};

void main() {
  group('서버 통신', () {
    late FakeApi server;
    late ApiReportRepository repo;

    setUp(() {
      server = FakeApi();
      repo = ApiReportRepository(server.dio);
    });

    test('도착한 리포트의 달, 도착 시각, 읽음 여부를 받는다', () async {
      server.succeed({
        'items': [
          {
            'yearMonth': '2026-12',
            'publishedAt': '2027-01-01T00:05:10+09:00',
            'isNew': true,
          },
          {
            'yearMonth': '2026-10',
            'publishedAt': '2026-11-01T00:05:00+09:00',
            'isNew': false,
          },
        ],
      });
      final published = await repo.fetchPublishedReports();
      expect(server.request.uri.path, '/api/v1/reports');
      expect(published.map((report) => (report.month, report.isNew)), [
        (december, true),
        (october, false),
      ]);
      expect(
        published.first.publishedAt,
        DateTime.utc(2026, 12, 31, 15, 5, 10),
      );
    });

    test('리포트 내용을 읽고 앱이 모르는 분류는 건너뛴다', () async {
      server.succeed(_november);
      final report = await repo.fetchReport(november);
      expect(server.request.uri.path, '/api/v1/reports/2026-11');
      final counts = report.counts;
      final before = report.previousCounts!;
      expect((counts.total, counts.praise, counts.needsCheck), (38, 24, 14));
      expect((before.total, before.praise, before.needsCheck), (32, 20, 12));
      expect(report.situations, {
        ReportSituation.praise: 24,
        ReportSituation.severe: 2,
      });
      expect(report.topIssues.map((i) => (i.cause, i.count, i.previousCount)), [
        (ReviewCause.packaging, 5, 3),
        (ReviewCause.quantity, 3, 0),
      ]);
      expect(report.summary, '라떼 칭찬이 많았어요.');
      expect(report.improvement!.suggestedNotice, '음료는 한 번 더 밀봉해서 보내 드려요.');
      final reaction = report.menuReactions.single;
      expect((reaction.menu, reaction.good, reaction.bad), ('라떼', 9, 1));
      final quote = report.praiseQuotes.single;
      expect((quote.replyId, quote.rating), ('7', null));
      expect(toKoreaTime(quote.createdAt).day, 26);
      expect(report.requests.single.label, '얼음 적게');
    });

    test('지난달 자료와 AI 문구가 없는 리포트도 읽는다', () async {
      server.succeed({
        ..._november,
        'summary': null,
        'previousCounts': null,
        'improvement': null,
        'topIssues': [
          {'cause': 'DELAY', 'count': 1, 'previousCount': null},
        ],
        'menuReactions': <Object>[],
        'praiseQuotes': <Object>[],
        'requests': <Object>[],
      });
      final report = await repo.fetchReport(november);
      expect(report.summary, isNull);
      expect(report.previousCounts, isNull);
      expect(report.improvement, isNull);
      expect(report.topIssues.single.previousCount, isNull);
    });

    test('리포트가 없는 달과 조회 실패를 구분한다', () async {
      server.fail(404, 'REPORT_NOT_FOUND');
      await expectLater(
        repo.fetchReport(november),
        throwsA(isA<ReportNotFound>()),
      );
      server.fail(500, 'INTERNAL_SERVER_ERROR');
      await expectLater(
        repo.fetchReport(november),
        throwsA(isA<DioException>()),
      );
    });

    test('읽은 달을 서버에 알린다', () async {
      server.succeed(null);
      await repo.markRead(november);
      expect(server.request.method, 'PATCH');
      expect(server.request.uri.path, '/api/v1/reports/2026-11/read');
    });
  });

  test('기기 시간대와 관계없이 한국 시간 0시에 월을 나눈다', () {
    expect(YearMonth.of(DateTime.utc(2026, 11, 30, 14, 59)), november);
    expect(YearMonth.of(DateTime.utc(2026, 11, 30, 15)), december);
    expect(
      YearMonth.of(DateTime.utc(2026, 12, 31, 15)),
      const YearMonth(2027, 1),
    );
    expect(december.start, DateTime.utc(2026, 11, 30, 15));
  });

  test('연도 경계의 월 이동과 연월 형식을 처리한다', () {
    expect(december.next, const YearMonth(2027, 1));
    expect(const YearMonth(2027, 1).previous, december);
    expect(YearMonth.tryParse('2026-11'), november);
    for (final invalid in ['2026-13', '2026-00', '2026-1', '', '2026-11-01']) {
      expect(YearMonth.tryParse(invalid), isNull, reason: invalid);
    }
  });

  test('도착 배너는 도착 직후부터 7일 동안만 제공한다', () async {
    Future<YearMonth?> banner(DateTime now) {
      final container = ProviderContainer.test(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          reportRepositoryProvider.overrideWithValue(
            FakeReportRepository(now: () => now),
          ),
        ],
      );
      container.listen(reportBannerProvider, (_, _) {});
      return container.read(reportBannerProvider.future);
    }

    final published = december.start;
    const second = Duration(seconds: 1);
    expect(await banner(published), november);
    expect(await banner(published.add(reportBannerPeriod - second)), november);
    expect(await banner(published.add(reportBannerPeriod)), isNull);
    // 첫 리포트가 오기 전이다.
    expect(await banner(november.start.subtract(second)), isNull);
  });
}
