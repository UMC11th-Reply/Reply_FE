import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';

import '../core/reply_buttons.dart';
import '../core/reply_feedback.dart';
import '../core/reply_inputs.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';

enum _Tone {
  friendly('친근함', '편안한 존댓말에 이모티콘 살짝', '맛있게 드셔 주셔서 감사해요 :) 다음에도 바삭하게 준비해 둘게요!'),
  polite('정중함', '격식 있는 존댓말, 이모티콘 없이', '소중한 리뷰 남겨 주셔서 감사합니다. 앞으로도 정성껏 준비하겠습니다.'),
  simple('담백함', '짧고 군더더기 없이', '맛있게 드셨다니 다행이에요. 또 찾아 주세요.'),
  cheerful('유쾌함', '밝은 말투에 이모지 한두 개', '바삭함 알아봐 주셨군요! 다음에도 바삭바삭 준비해 둘게요 ><'),
  personal('내 말투', '과거 답글로 학습한 말투', '크로플 맛있게 드셔 주셔서 감사해요 :) 또 들러 주세요!');

  const _Tone(this.title, this.description, this.example);
  final String title, description, example;
}

class ToneManagementScreen extends StatefulWidget {
  const ToneManagementScreen({super.key, required this.acceptedReplies});
  final List<String> acceptedReplies;

  @override
  State<ToneManagementScreen> createState() => _ToneManagementScreenState();
}

class _ToneManagementScreenState extends State<ToneManagementScreen> {
  final _draft = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _manualReplies = <String>[];
  bool _reflect = true;
  bool _manualLearning = false;
  _Tone _selected = _Tone.friendly;
  bool _adding = false;
  Timer? _notice;
  bool get _available => _reflect || _manualLearning;

  @override
  void dispose() {
    _notice?.cancel();
    _draft.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggle(bool value) {
    _notice?.cancel();
    setState(() {
      _reflect = value;
      _manualLearning = false;
      _notice = null;
      if (!value) {
        if (_selected == _Tone.personal) _selected = _Tone.friendly;
        _notice = Timer(const Duration(milliseconds: 2300), () {
          if (mounted) setState(() => _notice = null);
        });
      }
    });
  }

  void _showEditor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _adding && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _start() {
    _notice?.cancel();
    setState(() {
      _notice = null;
      _adding = true;
    });
    _focus.requestFocus();
    _showEditor();
  }

  void _finish({String? text}) {
    _focus.unfocus();
    setState(() {
      if (text != null) {
        _manualReplies.add(text);
        _manualLearning = true;
      }
      _adding = false;
    });
    _draft.clear();
  }

  @override
  Widget build(BuildContext context) {
    final hint = ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600);
    return Scaffold(
      backgroundColor: ReplyColors.background,
      body: SafeArea(
        child: Column(
          children: [
            ReplyTopBar(
              title: '말투 관리',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (event) {
                  if (event.depth == 0 && _adding && _focus.hasFocus) {
                    _showEditor();
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 4,
                          children: [
                            const ReplySectionTitle(title: '기본 말투'),
                            Text('AI가 답글을 만들 때 이 말투로 써요.', style: hint),
                            const SizedBox.shrink(),
                            for (final tone in _Tone.values)
                              _ToneOption(
                                tone: tone,
                                selected: _selected == tone,
                                available: tone != _Tone.personal || _available,
                                onTap: () => setState(() => _selected = tone),
                              ),
                          ],
                        ),
                      ),
                      ColoredBox(
                        color: ReplyColors.gray100,
                        child: SizedBox(
                          height: 13,
                          child: IgnorePointer(
                            child: OverflowBox(
                              minHeight: 0,
                              maxHeight: double.infinity,
                              minWidth: 0,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOut,
                                switchOutCurve: Curves.easeIn,
                                child: _notice == null
                                    ? null
                                    : const SizedBox(
                                        width: 282,
                                        child: ReplyToast(
                                          message: '아래 내 말투 학습에서 답글을 직접 추가하거나 스위치를 켜야 학습돼요',
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const ReplySectionTitle(title: '내 말투 학습'),
                            const SizedBox(height: 4),
                            Text(
                              '기존에 생성했던 AI 답글을 바탕으로\n사장님의 말투를 적용할 수 있어요.',
                              style: hint,
                            ),
                            const SizedBox(height: 16),
                            MergeSemantics(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 18,
                                ),
                                decoration: const BoxDecoration(
                                  color: ReplyColors.white,
                                  borderRadius: ReplyRadius.r18,
                                ),
                                child: Row(
                                  spacing: 16,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        spacing: 4,
                                        children: [
                                          const Text(
                                            '채택한 답글 반영하기',
                                            style: ReplyTextStyles.bodyMBold,
                                          ),
                                          Text(
                                            '내가 채택한 AI 답글의 말투와 표현을\n새로 만드는 답글에도 반영해요',
                                            style: hint,
                                          ),
                                        ],
                                      ),
                                    ),
                                    CupertinoSwitch(
                                      value: _reflect,
                                      activeTrackColor: ReplyColors.main500,
                                      inactiveTrackColor: ReplyColors.gray200,
                                      onChanged: _toggle,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              '직접 추가하기',
                              style: ReplyTextStyles.bodySBold.copyWith(
                                color: ReplyColors.gray800,
                              ),
                            ),
                            const SizedBox(height: 16),
                            for (final reply in [
                              if (_reflect) ...widget.acceptedReplies,
                              ..._manualReplies,
                            ])
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: ReplyColors.white,
                                  borderRadius: ReplyRadius.r14,
                                  border: Border.all(
                                    color: ReplyColors.gray200,
                                  ),
                                ),
                                child: Text(
                                  reply,
                                  style: ReplyTextStyles.bodyM,
                                ),
                              ),
                            if (_adding)
                              _editor()
                            else
                              ReplyButton.pill(
                                label: '+ 답글 추가',
                                type: ReplyPillType.gray,
                                onPressed: _start,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editor() => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 10,
      children: [
        ReplyInputField(
          controller: _draft,
          focusNode: _focus,
          placeholder: '',
          maxLength: 100,
          maxLines: null,
        ),
        Wrap(
          spacing: 8,
          children: [
            ReplyButton.pill(label: '취소', onPressed: () => _finish()),
            ValueListenableBuilder(
              valueListenable: _draft,
              builder: (context, value, _) {
                final text = value.text.trim();
                final valid =
                    text.isNotEmpty && value.text.characters.length <= 100;
                return ReplyButton.pill(
                  label: '추가',
                  type: ReplyPillType.dark,
                  onPressed: valid ? () => _finish(text: text) : null,
                );
              },
            ),
          ],
        ),
      ],
    ),
  );
}

class _ToneOption extends StatelessWidget {
  const _ToneOption({
    required this.tone,
    required this.selected,
    required this.available,
    required this.onTap,
  });
  final _Tone tone;
  final bool selected, available;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: selected,
    inMutuallyExclusiveGroup: true,
    enabled: available,
    child: Material(
      color: selected ? ReplyColors.main50 : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: ReplyRadius.r16,
        side: selected
            ? const BorderSide(color: ReplyColors.main300)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: ReplyRadius.r16,
        onTap: available ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? ReplyColors.white : null,
                    border: Border.all(
                      color: selected
                          ? ReplyColors.main500
                          : ReplyColors.gray200,
                      width: selected ? 6 : 1.5,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          tone.title,
                          style: ReplyTextStyles.bodyMBold.copyWith(
                            color: available
                                ? ReplyColors.black
                                : ReplyColors.gray400,
                          ),
                        ),
                        Text(
                          tone.description,
                          style: ReplyTextStyles.caption.copyWith(
                            color: ReplyColors.gray400,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '"${tone.example}"',
                      style: ReplyTextStyles.bodyS.copyWith(
                        color: available
                            ? ReplyColors.gray800
                            : ReplyColors.gray400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
