import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_tokens.dart';

// 피그마 하단 버튼 영역의 아래 여백. 홈 표시줄 높이를 포함한 값이다.
const _bottomInset = 34.0;

void leaveNotice(BuildContext context, {String fallback = '/'}) {
  if (Navigator.canPop(context)) {
    Navigator.pop(context);
  } else {
    GoRouter.maybeOf(context)?.go(fallback);
  }
}

/// 공지 화면의 공통 틀. 상단 바, 본문, 아래에 고정한 버튼으로 이뤄진다.
class NoticeScaffold extends StatelessWidget {
  const NoticeScaffold({
    super.key,
    required this.title,
    required this.onBack,
    required this.body,
    this.bottom,
  });

  final String title;
  final VoidCallback onBack;
  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: ReplyColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ReplyTopBar(title: title, onBack: onBack),
            Expanded(child: body),
            if (bottom case final bottom?)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  ReplySpacing.s20,
                  ReplySpacing.s12,
                  ReplySpacing.s20,
                  keyboardOpen
                      ? ReplySpacing.s12
                      : max(MediaQuery.paddingOf(context).bottom, _bottomInset),
                ),
                child: SizedBox(width: double.infinity, child: bottom),
              ),
          ],
        ),
      ),
    );
  }
}

class NoticeMessage extends StatelessWidget {
  const NoticeMessage({
    super.key,
    required this.message,
    this.actionLabel = '다시 시도',
    required this.onAction,
  });
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(ReplySpacing.s20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: ReplySpacing.s16,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
          ),
          ReplyButton.pill(
            label: actionLabel,
            type: ReplyPillType.dark,
            onPressed: onAction,
          ),
        ],
      ),
    ),
  );
}

class NoticeLoading extends StatelessWidget {
  const NoticeLoading({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(
      color: ReplyColors.main500,
      semanticsLabel: '불러오는 중',
    ),
  );
}
