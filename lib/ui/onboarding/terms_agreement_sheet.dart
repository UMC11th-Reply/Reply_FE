import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../core/reply_buttons.dart';
import '../core/reply_icon.dart';
import '../core/reply_tokens.dart';
import '../settings/legal_document_preview.dart';
import '../settings/legal_document_screen.dart';

/// 필수 약관에 동의하면 true, 닫으면 false를 돌려준다.
Future<bool> showTermsAgreement(BuildContext context) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ReplyColors.white,
      builder: (_) => const _TermsSheet(),
    ) ??
    false;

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
  // ponytail: 서버에 동의 내역을 보낼 때 선택 약관 값도 함께 돌려준다.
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
              margin: const EdgeInsets.only(top: 12, bottom: 26),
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
          const SizedBox(height: ReplySpacing.s16),
          _CheckRow(
            checked: _allAgreed,
            onTap: _toggleAll,
            child: Text(
              '전체 동의',
              style: ReplyTextStyles.bodyLBold.copyWith(
                color: ReplyColors.black,
              ),
            ),
          ),
          const Divider(height: 9, color: ReplyColors.gray100),
          for (final term in _Term.values)
            Row(
              children: [
                Expanded(
                  child: _CheckRow(
                    checked: _agreed.contains(term),
                    onTap: () => _toggle(term),
                    child: Text.rich(
                      TextSpan(
                        text: term.required ? '[필수]  ' : '[선택]  ',
                        style: TextStyle(
                          color: term.required
                              ? ReplyColors.main500
                              : ReplyColors.gray400,
                        ),
                        children: [
                          TextSpan(
                            text: term.label,
                            style: const TextStyle(color: ReplyColors.black),
                          ),
                        ],
                      ),
                      style: ReplyTextStyles.bodyMS,
                    ),
                  ),
                ),
                IconButton(
                  alignment: Alignment.centerRight,
                  padding: EdgeInsets.zero,
                  tooltip: '${term.documentTitle} 보기',
                  onPressed: () => _openDocument(term),
                  icon: const ReplyIcon(
                    ReplyGlyph.chevron,
                    size: 20,
                    color: ReplyColors.gray400,
                  ),
                ),
              ],
            ),
          const SizedBox(height: ReplySpacing.s18),
          ReplyButton.purple(
            label: '동의하고 시작하기',
            onPressed: _canStart ? () => Navigator.of(context).pop(true) : null,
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
  });

  final bool checked;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      checked: checked,
      enabled: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: ReplySpacing.s10,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: checked ? ReplyColors.main500 : ReplyColors.white,
                  shape: BoxShape.circle,
                  border: checked
                      ? null
                      : Border.all(color: ReplyColors.gray200),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: checked ? ReplyColors.white : ReplyColors.gray200,
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    ),
  );
}
