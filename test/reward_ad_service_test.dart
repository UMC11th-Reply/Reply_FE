import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:reply/data/services/reward_ad_service.dart';

/// 광고 SDK의 네이티브 쪽을 대신해, 정해 둔 순서로 광고 이벤트를 보낸다.
class _FakeSdk {
  _FakeSdk(this._messenger);

  final TestDefaultBinaryMessenger _messenger;
  final calls = <String>[];
  String? userId;
  List<(String, Map<String, Object?>)> onLoad = [];
  List<(String, Map<String, Object?>)> onShow = [];
  int? adId;

  Future<Object?> handle(MethodCall call) async {
    calls.add(call.method);
    switch (call.method) {
      case 'MobileAds#initialize':
        return InitializationStatus({});
      case 'loadRewardedAd':
        adId = (call.arguments as Map)['adId'] as int;
        for (final (name, arguments) in onLoad) {
          send(name, arguments);
        }
      case 'setServerSideVerificationOptions':
        final options =
            (call.arguments as Map)['serverSideVerificationOptions']
                as ServerSideVerificationOptions;
        userId = options.userId;
      case 'showAdWithoutView':
        for (final (name, arguments) in onShow) {
          send(name, arguments);
        }
    }
    return null;
  }

  void send(String name, [Map<String, Object?> arguments = const {}]) {
    _messenger.handlePlatformMessage(
      instanceManager.channel.name,
      instanceManager.channel.codec.encodeMethodCall(
        MethodCall('onAdEvent', {
          'adId': adId,
          'eventName': name,
          ...arguments,
        }),
      ),
      (_) {},
    );
  }
}

void main() {
  late _FakeSdk sdk;
  var memberId = () async => '12';
  final service = AdMobRewardAdService(() => memberId());
  const loaded = ('onAdLoaded', <String, Object?>{});
  const closed = ('adDidDismissFullScreenContent', <String, Object?>{});
  final earned = (
    'onRewardedAdUserEarnedReward',
    <String, Object?>{'rewardItem': RewardItem(5, 'reply')},
  );

  Future<void> run(WidgetTester tester, Future<void> Function() body) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final messenger = tester.binding.defaultBinaryMessenger;
    sdk = _FakeSdk(messenger);
    messenger.setMockMethodCallHandler(instanceManager.channel, sdk.handle);
    try {
      await body();
    } finally {
      messenger.setMockMethodCallHandler(instanceManager.channel, null);
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<RewardAdResult?> show(WidgetTester tester) async {
    RewardAdResult? result;
    service.show().then((value) => result = value).ignore();
    await tester.pump();
    await tester.pump();
    return result;
  }

  testWidgets('광고를 끝까지 보고 닫으면 완료로 본다', (tester) async {
    await run(tester, () async {
      sdk.onLoad = [loaded];
      sdk.onShow = [earned, closed];
      expect(await show(tester), RewardAdResult.completed);
      expect(sdk.userId, '12');
      expect(sdk.calls.last, 'disposeAd');
    });
  });

  testWidgets('회원 번호를 모르면 보상을 줄 수 없어 광고를 띄우지 않는다', (tester) async {
    memberId = () async => throw Exception();
    addTearDown(() => memberId = () async => '12');
    await run(tester, () async {
      sdk.onLoad = [loaded];
      expect(await show(tester), RewardAdResult.failed);
      expect(sdk.calls, isNot(contains('loadRewardedAd')));
    });
  });

  testWidgets('보상 전에 닫으면 중단으로 본다', (tester) async {
    await run(tester, () async {
      sdk.onLoad = [loaded];
      sdk.onShow = [closed];
      expect(await show(tester), RewardAdResult.dismissed);
    });
  });

  testWidgets('보상을 받아도 광고를 닫을 때까지 기다린다', (tester) async {
    await run(tester, () async {
      sdk.onLoad = [loaded];
      sdk.onShow = [earned];
      expect(await show(tester), isNull);
      expect(sdk.calls, isNot(contains('disposeAd')));
      sdk.send('adDidDismissFullScreenContent');
      await tester.pump();
    });
  });

  testWidgets('불러오지 못하거나 띄우지 못하면 실패로 본다', (tester) async {
    await run(tester, () async {
      sdk.onLoad = [
        (
          'onAdFailedToLoad',
          {'loadAdError': LoadAdError(3, 'test', 'no fill', null)},
        ),
      ];
      expect(await show(tester), RewardAdResult.failed);

      sdk.onLoad = [loaded];
      sdk.onShow = [
        (
          'didFailToPresentFullScreenContentWithError',
          {'error': AdError(1, 'test', 'not ready')},
        ),
      ];
      expect(await show(tester), RewardAdResult.failed);
    });
  });

  testWidgets('15초 안에 안 오면 실패로 보고, 늦게 온 광고는 띄우지 않는다', (tester) async {
    await run(tester, () async {
      RewardAdResult? result;
      service.show().then((value) => result = value).ignore();
      await tester.pump(const Duration(seconds: 14));
      expect(result, isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(result, RewardAdResult.failed);

      sdk.send('onAdLoaded');
      await tester.pump();
      expect(sdk.calls.last, 'disposeAd');
      expect(sdk.calls, isNot(contains('showAdWithoutView')));
    });
  });
}
