import 'dart:math';

import 'package:flutter/material.dart';

import 'reply_tokens.dart';

// 피그마 하단 버튼 영역의 아래 여백. 홈 표시줄 높이를 포함한 값이다.
const _bottomInset = 34.0;

/// 하단 버튼의 아래 여백. Scaffold 안에서는 키보드 높이를 알 수 없어 그 바깥의 context를 받는다.
///
/// 키보드가 내려온 만큼 여백을 늘려, 다 내려간 순간 버튼이 튀지 않게 한다.
double formBottomInset(BuildContext context) {
  final safeArea = MediaQuery.viewPaddingOf(context).bottom;
  final keyboard = MediaQuery.viewInsetsOf(context).bottom;
  return max(ReplySpacing.s12, max(safeArea, _bottomInset) - keyboard);
}

/// 입력칸이나 누를 수 있는 버튼이 아닌 곳을 누르면 키보드를 내린다.
///
/// 앱 전체를 한 번 감싸므로 화면마다 따로 넣지 않는다.
class DismissKeyboardOnTap extends StatelessWidget {
  const DismissKeyboardOnTap({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: () {
      final focus = FocusManager.instance.primaryFocus;
      // 입력 중이 아니면 화면 자체가 포커스를 갖고 있어 그대로 둔다.
      if (focus is! FocusScopeNode) focus?.unfocus();
    },
    child: child,
  );
}
