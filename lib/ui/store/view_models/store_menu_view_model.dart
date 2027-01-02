import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/store_repository.dart';
import '../../../domain/models/store_info.dart';
import '../../core/reply_text_limit.dart';
import 'store_draft_view_model.dart';

const menuNameMaxLength = 20;

enum MenuAddResult { added, empty, tooLong, duplicated, full }

class StoreMenuViewModel extends StoreDraftViewModel<List<String>> {
  @override
  Future<List<String>> load() =>
      ref.watch(storeRepositoryProvider).fetchMenus();

  @override
  Future<void> persist(List<String> value) =>
      ref.read(storeRepositoryProvider).saveMenus(value);

  @override
  bool isSame(List<String> a, List<String> b) => listEquals(a, b);

  MenuAddResult add(String input) {
    final name = input.trim();
    final menus = state.value?.value ?? const <String>[];
    if (name.isEmpty) return MenuAddResult.empty;
    if (replyTextLength(name) > menuNameMaxLength) {
      return MenuAddResult.tooLong;
    }
    if (menus.length >= storeMenuMaxCount) return MenuAddResult.full;
    if (menus.contains(name)) return MenuAddResult.duplicated;
    edit((value) => [...value, name]);
    return MenuAddResult.added;
  }

  void remove(String name) =>
      edit((value) => [...value.where((menu) => menu != name)]);

  /// 지운 메뉴를 원래 자리에 되돌린다. 그사이 목록이 다 찼으면 false.
  bool restore(String name, int index) {
    final menus = state.value?.value ?? const <String>[];
    if (menus.contains(name)) return true;
    if (menus.length >= storeMenuMaxCount) return false;
    edit((value) => [...value]..insert(min(index, value.length), name));
    return true;
  }
}

final storeMenuViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      StoreMenuViewModel,
      StoreDraft<List<String>>
    >(StoreMenuViewModel.new, retry: (_, _) => null);
