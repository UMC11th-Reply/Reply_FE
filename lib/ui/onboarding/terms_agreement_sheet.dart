import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../core/reply_buttons.dart';
import '../core/reply_icon.dart';
import '../core/reply_tokens.dart';
import '../settings/legal_document_preview.dart';
import '../settings/legal_document_screen.dart';
import 'onboarding_check.dart';

/// 동의한 약관의 종류(SERVICE 등)를 돌려준다. 닫으면 null이다.
Future<Set<String>?> showTermsAgreement(BuildContext context) =>
    showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ReplyColors.white,
      barrierColor: const Color(0x73000000),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _TermsSheet(),
    );

/// 이름은 서버의 약관 type 값과 같다.
enum _Term {
  service('서비스 이용약관 동의', '이용약관'),
  privacy('개인정보 수집 및 이용 동의', '개인정보 처리방침'),
  marketing('마케팅 정보 받기', '마케팅 정보 받기', required: false);

  const _Term(this.label, this.documentTitle, {this.required = true});
  final String label;
  final String documentTitle;
  final bool required;

  List<LegalSection> get sections => switch (this) {
    _ when !kDebugMode => const [],
    service => termsPreviewSections,
    privacy => privacyPreviewSections,
    marketing => const [],
  };
}

class _TermsSheet extends StatefulWidget {
  const _TermsSheet();

  @override
  State<_TermsSheet> createState() => _TermsSheetState();
}

class _TermsSheetState extends State<_TermsSheet> {
  final _agreed = <_Term>{};

  bool get _allAgreed => _agreed.length == _Term.values.length;
  bool get _canStart =>
      _Term.values.every((term) => !term.required || _agreed.contains(term));

  void _toggleAll() => setState(() {
    if (_allAgreed) {
      _agreed.clear();
    } else {
      _agreed.addAll(_Term.values);
    }
  });

  void _toggle(_Term term) => setState(() {
    if (!_agreed.remove(term)) _agreed.add(term);
  });

  void _openDocument(_Term term) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => LegalDocumentScreen(
        title: term.documentTitle,
        onBack: () => Navigator.of(context).pop(),
        sections: term.sections,
        effectiveDateLabel: term.sections.isEmpty
            ? null
            : legalPreviewEffectiveDate,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 34),
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 24),
              decoration: const BoxDecoration(
                color: ReplyColors.gray200,
                borderRadius: ReplyRadius.r100,
              ),
            ),
          ),
          Text(
            '서비스 이용에 동의해 주세요',
            style: ReplyTextStyles.bodyLBold.copyWith(color: ReplyColors.black),
          ),
          const SizedBox(height: ReplySpacing.s12),
          _CheckRow(
            checked: _allAgreed,
            size: 24,
            minHeight: 62,
            onTap: _toggleAll,
            child: Text(
              '전체 동의',
              style: ReplyTextStyles.bodyLBold.copyWith(
                color: ReplyColors.black,
              ),
            ),
          ),
          const Divider(height: 1, color: ReplyColors.gray100),
          const SizedBox(height: ReplySpacing.s4),
          for (final term in _Term.values)
            Row(
              children: [
                Expanded(
                  child: _CheckRow(
                    checked: _agreed.contains(term),
                    onTap: () => _toggle(term),
                    child: Row(
                      spacing: ReplySpacing.s12,
                      children: [
                        Text(
                          term.required ? '[필수]' : '[선택]',
                          style: ReplyTextStyles.bodySMedium.copyWith(
                            color: _agreed.contains(term)
                                ? ReplyColors.main500
                                : ReplyColors.gray400,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            term.label,
                            style: ReplyTextStyles.bodyM.copyWith(
                              color: ReplyColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  alignment: Alignment.centerRight,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  tooltip: '${term.documentTitle} 보기',
                  onPressed: () => _openDocument(term),
                  icon: const ReplyIcon(
                    ReplyGlyph.chevron,
                    size: 20,
                    color: Color(0xFFB5B7BC),
                  ),
                ),
              ],
            ),
          const SizedBox(height: ReplySpacing.s20),
          ReplyButton.purple(
            label: '동의하고 시작하기',
            onPressed: _canStart
                ? () => Navigator.of(
                    context,
                  ).pop({for (final term in _agreed) term.name.toUpperCase()})
                : null,
          ),
        ],
      ),
    ),
  );
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.checked,
    required this.onTap,
    required this.child,
    this.size = 22,
    this.minHeight = 48,
  });

  final bool checked;
  final VoidCallback onTap;
  final Widget child;
  final double size;
  final double minHeight;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      checked: checked,
      enabled: true,
      child: InkWell(
        onTap: onTap,
        // 체크 표시만 바뀌고 줄 배경은 칠하지 않는다.
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Row(
            spacing: ReplySpacing.s10,
            children: [
              OnboardingCheck(checked: checked, size: size),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    ),
  );
}
