import '../../domain/models/monthly_report.dart';
import '../../domain/models/reply_record.dart';
import 'mock_reply_repository.dart';
import 'mock_report_repository.dart';

/// 홈, 히스토리, 리포트가 함께 쓰는 합성 답글과 분석 결과.
class SampleReplies {
  factory SampleReplies(DateTime now) {
    final latest = YearMonth.of(now).previous;
    final entries = [
      for (final record in MockReplyRepository.recentSamples(now))
        _recentEntry(record),
      ..._pastEntries(latest),
    ];
    return SampleReplies._(entries, _texts(entries, latest));
  }

  const SampleReplies._(this.entries, this.texts);

  final List<MockReportEntry> entries;
  final Map<YearMonth, MockReportText> texts;

  List<ReplyRecord> get records => [for (final entry in entries) entry.record];
}

MockReportEntry _recentEntry(ReplyRecord record) => switch (record.id) {
  'sample-1' => MockReportEntry(record, goodMenus: const ['라떼', '초코 쿠키']),
  'sample-2' => MockReportEntry(record, issues: const ['포장']),
  'sample-3' => MockReportEntry(record, requests: const ['아이스 음료 얼음 적게']),
  'sample-4' => MockReportEntry(record, issues: const ['위생']),
  _ => MockReportEntry(record),
};

/// [latest]의 수치는 Figma 월별 리포트 시안(13:13252)과 같다.
List<MockReportEntry> _pastEntries(YearMonth latest) => [
  ..._monthEntries(
    latest,
    praise: 24,
    complaint: 8,
    request: 4,
    severe: 2,
    issues: {'포장': 5, '배달, 대기 지연': 4, '양': 3},
    goodMenus: {'라떼': 9, '초코 쿠키': 6, '치즈 케이크': 4},
    badMenus: {'라떼': 1, '치즈 케이크': 2},
    requests: {'아이스 음료 얼음 적게': 3, '포크 넣어 주세요': 2, '빨대는 빼 주세요': 1},
    quotes: {
      26: ('라떼가 진하고 쿠키도 너무 맛있었어요!', ['라떼', '초코 쿠키']),
      14: ('포장이 깔끔하고 케이크가 촉촉해요. 또 시킬게요.', ['치즈 케이크']),
    },
  ),
  ..._monthEntries(
    latest.previous,
    praise: 20,
    complaint: 8,
    request: 3,
    severe: 1,
    issues: {'배달, 대기 지연': 5, '포장': 3, '양': 3},
    goodMenus: {'라떼': 8, '초코 쿠키': 5, '치즈 케이크': 3},
    badMenus: {'초코 쿠키': 1},
    requests: {'아이스 음료 얼음 적게': 2, '포크 넣어 주세요': 1},
    quotes: {
      21: ('쿠키가 바삭하고 라떼랑 잘 어울려요.', ['라떼', '초코 쿠키']),
    },
  ),
  ..._monthEntries(
    latest.previous.previous,
    praise: 17,
    complaint: 6,
    request: 3,
    severe: 1,
    issues: {'배달, 대기 지연': 4, '포장': 2, '양': 1},
    goodMenus: {'라떼': 6, '치즈 케이크': 4},
    badMenus: {'라떼': 1},
    requests: {'빨대는 빼 주세요': 2},
    quotes: {
      18: ('치즈 케이크가 부드러워서 자주 주문해요.', ['치즈 케이크']),
    },
  ),
];

Map<YearMonth, MockReportText> _texts(
  List<MockReportEntry> entries,
  YearMonth latest,
) {
  // 월초에는 최근 예시가 지난달에 포함되므로 문구의 건수도 기록에서 센다.
  int packaging(YearMonth month) => entries
      .where((entry) => entry.month == month && entry.issues.contains('포장'))
      .length;
  final increase = packaging(latest) - packaging(latest.previous);
  return {
    latest: (
      summary: '라떼 칭찬이 꾸준히 많았어요.\n포장 이야기는 지난달보다 늘었어요.',
      improvement: ReportImprovement(
        headline: '포장 이야기가 지난달보다 $increase건 늘었어요.',
        evidence: "'음료가 새서 왔어요' 같은 리뷰가 많았어요.",
        suggestedNotice: '음료는 한 번 더 밀봉해서 보내 드려요.',
      ),
    ),
    latest.previous: (
      summary: '라떼와 쿠키 칭찬이 많았어요.\n배달 시간 이야기는 지난달보다 늘었어요.',
      improvement: const ReportImprovement(
        headline: '배달 이야기가 지난달보다 1건 늘었어요.',
        evidence: "'예상보다 늦게 왔어요' 같은 리뷰가 많았어요.",
        suggestedNotice: '주문이 몰리면 조금 늦을 수 있어요.',
      ),
    ),
    latest.previous.previous: (
      summary: '치즈 케이크를 다시 찾는 손님이 많았어요.',
      improvement: null,
    ),
  };
}

List<MockReportEntry> _monthEntries(
  YearMonth month, {
  required int praise,
  required int complaint,
  required int request,
  required int severe,
  required Map<String, int> issues,
  required Map<String, int> goodMenus,
  required Map<String, int> badMenus,
  required Map<String, int> requests,
  required Map<int, (String, List<String>)> quotes,
}) {
  final quoteList = quotes.entries.toList();
  final unhappy = complaint + severe;
  // 인용문에 나온 메뉴를 먼저 배정하고 남은 언급 수만 다른 칭찬에 나눈다.
  final otherMenus = {
    for (final MapEntry(:key, :value) in goodMenus.entries)
      key:
          value - quotes.values.where((quote) => quote.$2.contains(key)).length,
  };
  MockReportEntry entry(ReplyFilter situation, int index, {int? group}) {
    final isPraise = situation == ReplyFilter.praise;
    final quote = isPraise && index < quoteList.length
        ? quoteList[index]
        : null;
    final good = !isPraise
        ? <String>[]
        : quote?.value.$2 ??
              _share(
                otherMenus,
                index - quoteList.length,
                praise - quoteList.length,
              );
    final issue = group == null ? <String>[] : _share(issues, group, unhappy);
    final bad = group == null ? <String>[] : _share(badMenus, group, unhappy);
    final wanted = situation == ReplyFilter.request
        ? _share(requests, index, request)
        : <String>[];
    final day = quote?.key ?? 1 + index % 28;
    return MockReportEntry(
      ReplyRecord(
        id: 'report-$month-${situation.name}-$index',
        createdAt: month.start.add(
          Duration(days: day - 1, hours: 12, minutes: index),
        ),
        situation: situation,
        category: isPraise
            ? '맛'
            : issue.isNotEmpty
            ? issue.first
            : '기타',
        urgent: situation == ReplyFilter.severe,
        rating: switch (situation) {
          ReplyFilter.praise => 5,
          ReplyFilter.request => 4,
          ReplyFilter.complaint => 3,
          _ => 1,
        },
        review:
            quote?.value.$1 ??
            _review(good: good, issues: issue, bad: bad, requests: wanted),
        reply: switch (situation) {
          ReplyFilter.praise => '맛있게 드셔 주셔서 감사해요. 다음에도 정성껏 준비할게요.',
          ReplyFilter.request => '말씀해 주셔서 감사해요. 다음 주문 때 꼭 챙겨 드릴게요.',
          _ => '불편을 드려 죄송합니다. 말씀해 주신 부분을 바로 확인할게요.',
        },
      ),
      quoted: quote != null,
      goodMenus: good,
      issues: issue,
      badMenus: bad,
      requests: wanted,
    );
  }

  return [
    for (var i = 0; i < praise; i++) entry(ReplyFilter.praise, i),
    for (var i = 0; i < complaint; i++)
      entry(ReplyFilter.complaint, i, group: i),
    for (var i = 0; i < severe; i++)
      entry(ReplyFilter.severe, i, group: complaint + i),
    for (var i = 0; i < request; i++) entry(ReplyFilter.request, i),
  ];
}

/// 히스토리에 보이는 리뷰 내용이 리포트의 분석 항목과 어긋나지 않게 만든다.
String _review({
  required List<String> good,
  required List<String> issues,
  required List<String> bad,
  required List<String> requests,
}) {
  final sentences = [
    if (good.isNotEmpty) '${good.join(', ')} 맛있게 먹었어요!',
    for (final issue in issues)
      switch (issue) {
        '포장' => '음료가 새서 왔어요.',
        '배달, 대기 지연' => '예상보다 늦게 왔어요.',
        _ => '생각보다 양이 적었어요.',
      },
    if (bad.isNotEmpty) '${bad.join(', ')} 맛은 조금 아쉬웠어요.',
    if (requests.isNotEmpty) '${requests.join(', ')} 부탁드려요.',
  ];
  return sentences.isEmpty ? '잘 받았어요. 감사합니다.' : sentences.join(' ');
}

/// 항목별 언급 수를 리뷰 [size]건에 차례로 나눠, [index]번째 리뷰의 몫을 돌려준다.
List<String> _share(Map<String, int> counts, int index, int size) {
  final labels = [
    for (final MapEntry(:key, :value) in counts.entries)
      for (var i = 0; i < value; i++) key,
  ];
  return [for (var i = index; i < labels.length; i += size) labels[i]];
}
