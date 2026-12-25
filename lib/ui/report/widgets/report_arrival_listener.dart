import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/monthly_report.dart';
import '../../core/reply_feedback.dart';
import '../view_models/report_view_model.dart';

/// 홈을 감싸 새 리포트의 도착 팝업을 월마다 한 번 표시한다.
class ReportArrivalListener extends ConsumerStatefulWidget {
  const ReportArrivalListener({
    super.key,
    required this.onOpenReport,
    required this.child,
  });
  final ValueChanged<YearMonth> onOpenReport;
  final Widget child;

  @override
  ConsumerState<ReportArrivalListener> createState() => _ArrivalState();
}

class _ArrivalState extends ConsumerState<ReportArrivalListener> {
  late final AppLifecycleListener _lifecycle;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    // 앱을 종료하지 않고 달이 바뀐 뒤 돌아온 경우에도 확인한다.
    _lifecycle = AppLifecycleListener(onResume: _check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || !mounted) return;
    _checking = true;
    try {
      final arrival = ref.read(reportArrivalProvider);
      final month = await arrival.pending();
      if (month == null || !mounted) return;
      // 다른 화면이나 팝업이 위에 있으면 다음 홈 진입 때 알린다.
      if (Navigator.of(context, rootNavigator: true).canPop()) return;
      final opened = showDialog<bool>(
        context: context,
        barrierColor: const Color(0x73000000),
        useSafeArea: false,
        builder: (context) {
          // 시안처럼 화면 한가운데에 두도록 위아래 여백을 같게 한다.
          final padding = MediaQuery.paddingOf(context);
          return SafeArea(
            minimum: EdgeInsets.symmetric(
              vertical: math.max(padding.top, padding.bottom),
            ),
            child: ReplyDialog(
              title: '${month.month}월 리포트가 도착했어요',
              description: '한 달 동안 받은 칭찬과 아쉬운 점,\n자주 나온 요청을 정리했어요',
              confirmLabel: '리포트 보기',
              cancelLabel: '다음에 볼게요',
              onConfirm: () => Navigator.pop(context, true),
              onCancel: () => Navigator.pop(context, false),
            ),
          );
        },
      );
      // 저장에 실패해도 팝업 사용을 막지 않는다. 다음 실행 때 다시 표시된다.
      unawaited(arrival.markShown(month).catchError((_) {}));
      if (await opened == true && mounted) widget.onOpenReport(month);
    } catch (_) {
      // 팝업은 부가 안내이므로 조회에 실패하면 홈만 표시한다.
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
