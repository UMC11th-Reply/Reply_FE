import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/profile_photo_picker.dart';
import '../../../domain/models/store_info.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';

final profilePhotoPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => pickProfilePhoto,
);

/// 동그란 가게 사진 (2205:19968). 올린 사진이 없으면 업종 아이콘을 보여 준다.
class StoreProfilePhoto extends StatelessWidget {
  const StoreProfilePhoto({
    super.key,
    required this.size,
    required this.category,
    required this.photo,
  });

  final double size;
  final StoreCategory? category;
  final StorePhoto? photo;

  @override
  Widget build(BuildContext context) {
    // 업종을 불러오기 전이나 아직 고르지 않았을 때는 앱 로고를 보여 준다 (2218:22158).
    final icon = Padding(
      padding: EdgeInsets.all(size / 12),
      child: Image.asset(
        'assets/ui/store_${category?.name ?? 'reply'}.png',
        excludeFromSemantics: true,
      ),
    );
    final ImageProvider? image = switch (photo) {
      null => null,
      SavedStorePhoto(:final url) => NetworkImage(url),
      PickedStorePhoto(:final bytes) => MemoryImage(bytes),
    };
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: ReplyColors.white,
        shape: BoxShape.circle,
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: image == null && category == null
              ? ReplyColors.gray200
              : ReplyColors.gray100,
        ),
      ),
      child: image == null
          ? icon
          : Image(
              image: image,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => icon,
            ),
    );
  }
}

/// 가게 프로필의 사진과 [사진 올리기], [지우기] 버튼 (2205:19974).
class StoreProfilePhotoField extends ConsumerStatefulWidget {
  const StoreProfilePhotoField({
    super.key,
    required this.profile,
    required this.onChanged,
  });

  final StoreProfile profile;
  final ValueChanged<Uint8List?> onChanged;

  @override
  ConsumerState<StoreProfilePhotoField> createState() =>
      _StoreProfilePhotoFieldState();
}

class _StoreProfilePhotoFieldState
    extends ConsumerState<StoreProfilePhotoField> {
  bool _isPicking = false;

  Future<void> _pick() async {
    if (_isPicking) return;
    _isPicking = true;
    try {
      final photo = await ref.read(profilePhotoPickerProvider)();
      if (photo != null && mounted) widget.onChanged(photo);
    } catch (error) {
      if (!mounted) return;
      showReplyToast(context, switch (error) {
        UnsupportedPhotoException() =>
          'JPG, PNG, HEIC 사진만,\n한 장에 10MB까지 올릴 수 있어요',
        PlatformException(:final code)
            when code.startsWith('photo_access_denied') ||
                code == 'photo_access_restricted' =>
          '사진 접근이 제한되어 있어요.\n설정에서 사진 권한을 확인해 주세요',
        _ => '사진을 불러오지 못했어요. 다시 선택해 주세요',
      }, aboveButton: true);
    } finally {
      _isPicking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final StoreProfile(:category, :photo) = widget.profile;
    return Column(
      spacing: ReplySpacing.s16,
      children: [
        Semantics(
          image: true,
          label: photo == null ? '업종 아이콘' : '가게 사진',
          child: StoreProfilePhoto(size: 96, category: category, photo: photo),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: ReplySpacing.s8,
          runSpacing: ReplySpacing.s8,
          children: [
            ReplyButton.pill(
              label: '사진 올리기',
              type: ReplyPillType.gray,
              onPressed: _pick,
            ),
            ReplyButton.pill(
              label: '지우기',
              type: ReplyPillType.gray,
              onPressed: () => widget.onChanged(null),
            ),
          ],
        ),
      ],
    );
  }
}
