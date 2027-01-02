import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/domain/models/reply_tone.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_inputs.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_text_limit.dart';
import '../../core/reply_tokens.dart';
import '../view_models/tone_view_model.dart';
import 'tone_sample_row.dart';

class ToneManagementScreen extends ConsumerStatefulWidget {
  const ToneManagementScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  ConsumerState<ToneManagementScreen> createState() =>
      _ToneManagementScreenState();
}

class _ToneManagementScreenState extends ConsumerState<ToneManagementScreen> {
  final _draft = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _adding = false;
  int? _openId;
  Timer? _noticeTimer;
  String? _notice;
  static const _inactive = '아래 내 말투 학습에서 답글을 직접 추가하거나 스위치를 켜야 학습돼요';
  static const _duplicate = '이미 추가한 답글이에요.';
  static const _limit = '최대 20개까지 추가할 수 있어요. 안 쓰는 답글을 지우고 추가해 주세요';

  @override
  void dispose() {
    _noticeTimer?.cancel();
    _draft.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toggle(bool value) {
    ref.read(toneViewModelProvider.notifier).toggle(value);
    _setNotice(
      !value && !ref.read(toneViewModelProvider).personalAvailable
          ? _inactive
          : null,
    );
  }

  void _select(ReplyTone tone) {
    if (tone == ReplyTone.personal &&
        !ref.read(toneViewModelProvider).personalAvailable) {
      _setNotice(_inactive);
      return;
    }
    ref.read(toneViewModelProvider.notifier).select(tone);
  }

  void _setNotice(String? message) {
    _noticeTimer?.cancel();
    setState(() => _notice = message);
    if (message != null) {
      _noticeTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _notice = null);
      });
    }
  }

  void _edit(int id, String text) {
    final result = ref.read(toneViewModelProvider.notifier).editReply(id, text);
    _setNotice(result == SampleResult.duplicate ? _duplicate : null);
  }

  void _delete(int id) {
    ref.read(toneViewModelProvider.notifier).removeReply(id);
    _openId = null;
    _setNotice(null);
  }

  void _showEditor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _adding && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _start() {
    _noticeTimer?.cancel();
    setState(() {
      _notice = null;
      _openId = null;
      _adding = true;
    });
    _focus.requestFocus();
    _showEditor();
  }

  void _finish({String? text}) {
    if (text != null) {
      final result = ref.read(toneViewModelProvider.notifier).addReply(text);
      if (result == SampleResult.duplicate) {
        _setNotice(_duplicate);
        return;
      }
      if (result == SampleResult.invalid) return;
    }
    _focus.unfocus();
    _adding = false;
    _draft.clear();
    _setNotice(ref.read(toneViewModelProvider).isFull ? _limit : null);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(toneViewModelProvider);
    final hint = ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600);
    return Scaffold(
      backgroundColor: ReplyColors.background,
      body: SafeArea(
        child: Column(
          children: [
            ReplyTopBar(
              title: '말투 관리',
              onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NotificationListener<ScrollMetricsNotification>(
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
                                for (final tone in ReplyTone.values)
                                  _ToneOption(
                                    tone: tone,
                                    selected: state.selected == tone,
                                    available:
                                        tone != ReplyTone.personal ||
                                        state.personalAvailable,
                                    onTap: () => _select(tone),
                                  ),
                              ],
                            ),
                          ),
                          const ColoredBox(
                            color: ReplyColors.gray100,
                            child: SizedBox(height: 13),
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
                                                style:
                                                    ReplyTextStyles.bodyMBold,
                                              ),
                                              Text(
                                                '내가 채택한 AI 답글의 말투와 표현을\n새로 만드는 답글에도 반영해요',
                                                style: hint,
                                              ),
                                            ],
                                          ),
                                        ),
                                        CupertinoSwitch(
                                          value: state.reflect,
                                          activeTrackColor: ReplyColors.main500,
                                          inactiveTrackColor:
                                              ReplyColors.gray200,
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
                                for (final sample in state.manualReplies)
                                  Padding(
                                    key: ValueKey(sample.id),
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: ToneSampleRow(
                                      sample: sample,
                                      open: _openId == sample.id,
                                      onOpen: (open) => setState(
                                        () => _openId = open ? sample.id : null,
                                      ),
                                      onSave: (value) =>
                                          _edit(sample.id, value),
                                      onDelete: () => _delete(sample.id),
                                    ),
                                  ),
                                if (_adding)
                                  _editor()
                                else if (!state.isFull)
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
                  IgnorePointer(
                    child: Align(
                      alignment: _notice == _inactive
                          ? const Alignment(0, 0.25)
                          : Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          child: _notice == null
                              ? null
                              : ConstrainedBox(
                                  key: ValueKey(_notice),
                                  constraints: const BoxConstraints(
                                    maxWidth: 282,
                                  ),
                                  child: ReplyToast(message: _notice!),
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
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
          maxLength: ToneState.maxLength,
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
                    text.isNotEmpty &&
                    replyTextLength(value.text) <= ToneState.maxLength;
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
  final ReplyTone tone;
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
        onTap: onTap,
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
