import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// 서버와 DB가 세는 방법으로 센 글자 수. ❤️처럼 2자로 세는 이모지가 있다.
int replyTextLength(String text) => text.runes.length;

/// limit자까지 남긴다. 이모지가 중간에 잘려 다른 모양이 되지 않게 통째로 뺀다.
String truncateReplyText(String text, int limit) {
  final kept = StringBuffer();
  var length = 0;
  for (final character in text.characters) {
    length += replyTextLength(character);
    if (length > limit) break;
    kept.write(character);
  }
  return kept.toString();
}

/// 글자 수를 넘으면 더 입력되지 않게 막는다. 한글을 조합하는 동안에는 끝날 때까지 기다린다.
class ReplyLengthFormatter extends TextInputFormatter {
  const ReplyLengthFormatter(this.limit);
  final int limit;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (replyTextLength(newValue.text) <= limit) return newValue;
    // 다 찼거나 한 글자만 더 적었으면 뒤쪽 글자가 밀려나지 않게 앞의 값을 그대로 둔다.
    final oldLength = replyTextLength(oldValue.text);
    if (!oldValue.composing.isValid &&
        (oldLength == limit ||
            oldLength < limit &&
                newValue.text.characters.length ==
                    oldValue.text.characters.length + 1)) {
      return oldValue;
    }
    if (newValue.composing.isValid) return newValue;
    final text = truncateReplyText(newValue.text, limit);
    int clamp(int offset) => offset > text.length ? text.length : offset;
    return TextEditingValue(
      text: text,
      selection: newValue.selection.copyWith(
        baseOffset: clamp(newValue.selection.baseOffset),
        extentOffset: clamp(newValue.selection.extentOffset),
      ),
    );
  }
}
