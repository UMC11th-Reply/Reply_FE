import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/services/keyboard_service.dart';
import '../core/reply_icon.dart';
import '../core/reply_tokens.dart';

/// A106 키보드 꺼짐 안내. Reply 키보드가 켜져 있으면 아무것도 그리지 않는다.
class KeyboardBanner extends StatefulWidget {
  const KeyboardBanner({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<KeyboardBanner> createState() => _KeyboardBannerState();
}

class _KeyboardBannerState extends State<KeyboardBanner> {
  late final AppLifecycleListener _lifecycle;
  var _visible = false;

  @override
  void initState() {
    super.initState();
    // 키보드는 iPhone 설정에서만 바뀌므로 앱으로 돌아올 때 다시 확인한다.
    _lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final enabled = await const KeyboardService().isReplyEnabled();
      if (mounted) setState(() => _visible = !enabled);
    } on MissingPluginException {
      // 상태를 알 수 없는 환경에서는 안내하지 않는다.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: ReplySpacing.s24),
      child: Semantics(
        button: true,
        child: Material(
          color: ReplyColors.black,
          borderRadius: ReplyRadius.r20,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 95),
              padding: const EdgeInsets.symmetric(
                horizontal: ReplySpacing.s20,
                vertical: ReplySpacing.s16,
              ),
              child: Row(
                spacing: ReplySpacing.s12,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: ReplySpacing.s4,
                      children: [
                        Text(
                          '키보드 설정을 확인해 주세요',
                          style: ReplyTextStyles.bodyLBold.copyWith(
                            color: ReplyColors.white,
                          ),
                        ),
                        Text(
                          '전체 접근을 켜야 키보드를 사용할 수 있어요!',
                          style: ReplyTextStyles.bodyS.copyWith(
                            color: ReplyColors.gray200,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: ReplyColors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const ReplyIcon(
                      ReplyGlyph.chevron,
                      size: 22,
                      color: ReplyColors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
