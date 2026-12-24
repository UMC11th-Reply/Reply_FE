import 'package:flutter/material.dart';

import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';

class LegalSection {
  const LegalSection({required this.heading, required this.body});

  final String heading;
  final String body;
}

/// 배포 시 공개가 확정된 문서만 본문으로 전달한다.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({
    super.key,
    required this.title,
    required this.onBack,
    this.sections = const [],
    this.effectiveDateLabel,
  });

  final String title;
  final VoidCallback onBack;
  final List<LegalSection> sections;
  final String? effectiveDateLabel;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          ReplyTopBar(title: title, onBack: onBack),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(ReplySpacing.s20),
              children: [
                if (sections.isEmpty)
                  Text(
                    '아직 공개된 문서가 없습니다.',
                    style: ReplyTextStyles.bodyS.copyWith(
                      color: ReplyColors.gray600,
                    ),
                  ),
                for (final section in sections) ...[
                  Text(
                    section.heading,
                    style: ReplyTextStyles.bodySBold.copyWith(
                      color: ReplyColors.black,
                    ),
                  ),
                  const SizedBox(height: ReplySpacing.s6),
                  SelectableText(
                    section.body,
                    style: ReplyTextStyles.bodyS.copyWith(
                      color: ReplyColors.gray600,
                    ),
                  ),
                  const SizedBox(height: ReplySpacing.s20),
                ],
                if (effectiveDateLabel case final label?
                    when sections.isNotEmpty)
                  Text(
                    label,
                    style: ReplyTextStyles.caption.copyWith(
                      color: ReplyColors.gray400,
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
