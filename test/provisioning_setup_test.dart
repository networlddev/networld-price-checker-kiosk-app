import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/core/utils/provisioning_setup.dart';
import 'package:netpospricechecker/core/utils/setup_qr.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('networld/provisioning_test');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('applies QR extras only after shop verification', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'getPending') {
        return {
          'shopUrl': 'http://shop.example:140',
          'setupCode': '12345678',
        };
      }
      expect(call.arguments, {'shopUrl': 'http://shop.example:140'});
      return true;
    });
    final setup = ProvisioningSetup(
      channel: channel,
      checkShop: (url) async {
        calls.add('check');
        expect(url.toString(), 'http://shop.example:140');
        return true;
      },
      saveConfiguration: (url) async {
        calls.add('save');
        expect(url.toString(), 'http://shop.example:140');
      },
    );
    expect(await setup.applyPending(), true);
    expect(calls, ['getPending', 'check', 'save', 'markConfigured']);
  });

  test('failed shop check never saves or completes provisioning', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return {'shopUrl': 'http://shop.example:140', 'setupCode': '12345678'};
    });
    final setup = ProvisioningSetup(
      channel: channel,
      checkShop: (_) async => false,
      saveConfiguration: (_) async => fail('must not save an invalid URL'),
    );
    await expectLater(setup.applyPending(), throwsA(isA<SetupQrException>()));
    expect(calls, ['getPending']);
  });
}
