import 'package:flutter/material.dart';

import '../core/reply_card.dart';
import '../core/reply_icon.dart';
import '../core/reply_theme.dart';
import 'widgets/notification_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final usage = GlobalKey();
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Reply',
                style: text.titleLarge?.copyWith(color: replyPrimary),
              ),
            ),
            Stack(
              children: [
                IconButton(
                  tooltip: '알림',
                  icon: const ReplyIcon(ReplyGlyph.bell),
                  onPressed: () => showNotificationSheet(
                    context,
                    onShowUsage: () {
                      final target = usage.currentContext;
                      if (target != null) {
                        Scrollable.ensureVisible(
                          target,
                          duration: const Duration(milliseconds: 250),
                        );
                      }
                    },
                  ),
                ),
                const Positioned(
                  top: 2,
                  right: 2,
                  child: IgnorePointer(child: NotificationBadge()),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text('사장님,', style: text.bodyMedium),
        Text('오늘도 답글 걱정 없이!', style: text.titleLarge),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: ReplyCard(
                key: usage,
                color: replyPrimary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '남은 AI 답글',
                      style: text.bodyMedium?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '—',
                      style: text.titleLarge?.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(child: ReplyCard(child: Text('다음 충전일\n—'))),
          ],
        ),
        const SizedBox(height: 24),
        Text('답글에 함께 들어가는 공지', style: text.titleMedium),
        const SizedBox(height: 8),
        const ReplyCard(child: Text('등록한 공지가 없어요.')),
        const SizedBox(height: 24),
        Text('최근 만든 답글', style: text.titleMedium),
        const SizedBox(height: 8),
        const ReplyCard(child: Text('아직 만든 답글이 없어요.')),
      ],
    );
  }
}
