import 'dart:math';

import 'package:flutter/services.dart';

import '../../../domain/models/store_info.dart';

/// 숫자만 받아 전화번호 모양으로 하이픈을 넣는다.
class StoreContactFormatter extends TextInputFormatter {
  const StoreContactFormatter();

  static final _notDigit = RegExp('[^0-9]');

  static String _digitsOf(String text) => text.replaceAll(_notDigit, '');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = _digitsOf(newValue.text);
    final text = _format(digits);
    final cursor = newValue.selection.extentOffset;
    final digitsBefore = cursor < 0
        ? digits.length
        : _digitsOf(newValue.text.substring(0, cursor)).length;
    // 가운데에 더 적어 끝 숫자가 밀려나면 막는다. 지우는 것은 막지 않는다.
    final isCut = digits.length > _digitsOf(text).length;
    final selection = oldValue.selection;
    final selected = selection.isValid
        ? selection.textInside(oldValue.text)
        : '';
    final isInserted =
        digits.length >
        _digitsOf(oldValue.text).length - _digitsOf(selected).length;
    if (isCut && isInserted && digitsBefore < digits.length) return oldValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: _offsetAfter(text, digitsBefore),
      ),
    );
  }

  /// 하이픈 바로 뒤에서 지워도 앞 숫자로 넘어가도록 하이픈 앞에 커서를 둔다.
  static int _offsetAfter(String text, int digitCount) {
    var offset = 0;
    for (var left = digitCount; left > 0 && offset < text.length; offset++) {
      if (text[offset] != '-') left--;
    }
    return offset;
  }

  static String _format(String digits) {
    final groups = _groups(digits);
    if (groups == null) {
      return digits.substring(0, min(digits.length, storeContactMaxLength));
    }
    final parts = <String>[];
    var start = 0;
    for (final size in groups) {
      if (start >= digits.length) break;
      final end = min(start + size, digits.length);
      parts.add(digits.substring(start, end));
      start = end;
    }
    return parts.join('-');
  }

  /// 하이픈으로 나눌 자릿수. 아는 번호 모양이 아니면 null이다.
  static List<int>? _groups(String digits) {
    final length = digits.length;
    if (digits.startsWith('02')) return [2, length > 9 ? 4 : 3, 4];
    if (digits.startsWith('050')) return [4, length > 11 ? 4 : 3, 4];
    if (digits.startsWith('0')) return [3, length > 10 ? 4 : 3, 4];
    if (length <= 8 && digits.startsWith(RegExp('1[568]'))) return const [4, 4];
    return null;
  }
}
