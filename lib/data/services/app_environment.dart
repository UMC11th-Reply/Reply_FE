import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 버그 신고와 함께 보내는 앱 버전과 기기. 기기를 구별하는 값은 담지 않는다.
Future<({String version, String device})> readAppEnvironment() async {
  final app = await PackageInfo.fromPlatform();
  final ios = await DeviceInfoPlugin().iosInfo;
  return (
    version: app.version,
    device: '${ios.modelName} · ${ios.systemName} ${ios.systemVersion}',
  );
}
