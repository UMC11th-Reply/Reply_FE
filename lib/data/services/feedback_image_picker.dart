import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

/// 사진 한 장의 최대 크기(10MB).
const _maxBytes = 10 * 1024 * 1024;

/// 사진첩에서 고른 사진을 올릴 수 있는 PNG로 준다. 고르지 않으면 null이다.
Future<Uint8List?> pickFeedbackScreenshot() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    requestFullMetadata: false,
    maxWidth: 2048,
    maxHeight: 2048,
  );
  return file == null ? null : encodeFeedbackScreenshot(file);
}

/// 올릴 수 없는 형식이거나 너무 크면 [FormatException]을 던진다.
Future<Uint8List> encodeFeedbackScreenshot(XFile file) async {
  // 고를 때 HEIC는 JPG로 바뀌고 GIF는 그대로 온다.
  if (file.name.toLowerCase().endsWith('.gif')) throw const FormatException();
  // 사진에 담긴 위치(EXIF)를 보내지 않도록 그림만 다시 저장한다.
  final codec = await ui.instantiateImageCodec(await file.readAsBytes());
  try {
    final frame = await codec.getNextFrame();
    try {
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null || data.lengthInBytes > _maxBytes) {
        throw const FormatException();
      }
      return data.buffer.asUint8List();
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
