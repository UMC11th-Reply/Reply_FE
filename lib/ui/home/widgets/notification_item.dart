import 'package:flutter/material.dart';

import '../../../domain/models/app_notification.dart';
import '../../core/reply_tokens.dart';

class NotificationItem extends StatelessWidget {
  const NotificationItem({
    super.key,
    required this.item,
    required this.time,
    required this.onTap,
  });

  final AppNotification item;
  final String time;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final unread = item.unread;
    final icon = switch (item.type) {
      NotificationType.monthlyReport => 'report',
      // 문의 답변은 전용 아이콘이 없어 공지와 같은 것을 쓴다.
      NotificationType.noticeExpired ||
      NotificationType.serviceNotice ||
      NotificationType.feedbackAnswer => 'megaphone',
      NotificationType.adReward ||
      NotificationType.monthlyRefill ||
      NotificationType.creditLow ||
      NotificationType.creditExhausted => 'refill',
    };
    return Semantics(
      button: true,
      label: unread ? '읽지 않음' : '읽음',
      child: Material(
        color: unread ? ReplyColors.main50 : ReplyColors.white,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: unread
                      ? ReplyColors.white
                      : ReplyColors.gray100,
                  child: Image.asset(
                    'assets/ui/notification_$icon.png',
                    width: 24,
                    height: 24,
                    excludeFromSemantics: true,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        item.title,
                        style: unread
                            ? ReplyTextStyles.bodyMSBold.copyWith(
                                color: ReplyColors.black,
                              )
                            : ReplyTextStyles.bodyMS.copyWith(
                                color: ReplyColors.gray600,
                              ),
                      ),
                      if (item.description case final description?)
                        Text(
                          description,
                          style: ReplyTextStyles.bodyS.copyWith(
                            color: ReplyColors.gray600,
                          ),
                        ),
                      Text(
                        time,
                        style: ReplyTextStyles.caption.copyWith(
                          color: ReplyColors.gray400,
                        ),
                      ),
                    ],
                  ),
                ),
                if (unread)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ReplyColors.main500,
                      ),
                      child: SizedBox.square(dimension: 6),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
