import 'package:flutter/material.dart';

import 'reply_icon.dart';
import 'reply_tokens.dart';

/// 제목과 메뉴 줄을 묶는다. [divider]가 true면 아래에 구분선을 그린다.
class ReplyMenuSection extends StatelessWidget {
  const ReplyMenuSection({
    super.key,
    required this.title,
    required this.children,
    this.divider = false,
  });

  final String title;
  final List<Widget> children;
  final bool divider;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          ReplySpacing.s20,
          ReplySpacing.s16,
          ReplySpacing.s20,
          ReplySpacing.s4,
        ),
        child: Text(
          title,
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
        ),
      ),
      ...children,
      const SizedBox(height: ReplySpacing.s8),
      if (divider)
        const Padding(
          padding: EdgeInsets.only(top: ReplySpacing.s8),
          child: Divider(
            height: 1,
            indent: ReplySpacing.s20,
            endIndent: ReplySpacing.s20,
            color: ReplyColors.gray100,
          ),
        ),
    ],
  );
}

/// My_Components / Menu Row (15:20168). 좌우 여백까지 포함한다.
class ReplyMenuRow extends StatelessWidget {
  const ReplyMenuRow({
    super.key,
    required this.title,
    this.subtitle,
    this.detail,
    this.chevron = true,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? detail;
  final bool chevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: 0,
    minVerticalPadding: ReplySpacing.s16,
    // 꺾쇠 아이콘 안쪽 여백 때문에 오른쪽을 4 줄여 화면 여백에 맞춘다.
    contentPadding: EdgeInsets.only(
      left: ReplySpacing.s20,
      right: chevron ? ReplySpacing.s16 : ReplySpacing.s20,
    ),
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ReplySpacing.s2,
      children: [
        Text(
          title,
          style: ReplyTextStyles.bodyMMedium.copyWith(color: ReplyColors.black),
        ),
        if (subtitle case final subtitle?)
          Text(
            subtitle,
            style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
          ),
      ],
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ReplySpacing.s8,
      children: [
        if (detail case final detail?)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 104),
            child: Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
            ),
          ),
        if (chevron)
          const ReplyIcon(
            ReplyGlyph.chevron,
            size: 20,
            color: ReplyColors.gray400,
          ),
      ],
    ),
    onTap: onTap,
  );
}
