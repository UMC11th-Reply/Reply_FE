import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/reply_app.dart';
import 'data/repositories/auth_repository.dart';
import 'ui/template/view_models/phrase_account_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'assets/fonts/Pretendard-OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(['Pretendard'], license);
  });
  final container = ProviderContainer();
  final auth = container.read(authRepositoryProvider);
  // Keychain을 읽지 못해도 앱은 켜지고 로그인부터 다시 한다.
  final signedIn = await auth.hasSession().catchError((_) => false);
  // 첫 화면부터 이전 계정의 문구가 보이지 않게 먼저 맞춘다.
  final phraseAccount = container.read(phraseAccountProvider.notifier);
  await phraseAccount.restore(signedIn: signedIn).catchError((_) {});
  final startLocation = await findStartLocation(signedIn: signedIn);
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: ReplyApp(initialLocation: startLocation),
    ),
  );
  // 앱을 켤 때마다 로그인 기간을 30일로 늘린다. 이미 만료됐으면 온보딩으로 간다.
  if (signedIn) phraseAccount.identify().ignore();
}
