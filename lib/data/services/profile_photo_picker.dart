import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

const profilePhotoMaxBytes = 10 * 1024 * 1024;

/// 형식이나 용량이 맞지 않는 사진.
class UnsupportedPhotoException implements Exception {
  const UnsupportedPhotoException();
}

/// 고르지 않고 닫으면 null.
Future<Uint8List?> pickProfilePhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  // 큰 파일을 모두 읽기 전에 용량부터 본다.
  if (await file.length() > profilePhotoMaxBytes) {
    throw const UnsupportedPhotoException();
  }
  final bytes = await file.readAsBytes();
  if (!isSupportedPhoto(bytes)) throw const UnsupportedPhotoException();
  // 깨진 파일은 화면에 그릴 수 없어 여기서 거른다.
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 1);
  codec.dispose();
  return bytes;
}

bool isSupportedPhoto(Uint8List bytes) => photoContentType(bytes) != null;

/// JPG, PNG, HEIC인지 파일 이름이 아니라 내용의 앞부분으로 확인한다. 다른 형식이면 null.
String? photoContentType(Uint8List bytes) {
  bool startsWith(List<int> signature, [int offset = 0]) =>
      bytes.length >= offset + signature.length &&
      signature.indexed.every((item) => bytes[offset + item.$1] == item.$2);

  if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return 'image/png';
  }
  final isHeic =
      startsWith('ftyp'.codeUnits, 4) &&
      const [
        'heic',
        'heix',
        'hevc',
        'hevx',
        'heim',
        'heis',
        'mif1',
        'msf1',
      ].any((brand) => startsWith(brand.codeUnits, 8));
  return isHeic ? 'image/heic' : null;
}
