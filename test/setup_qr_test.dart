import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/core/utils/setup_qr.dart';

void main() {
  const example = {
    'kind': 'networld-price-checker-setup',
    'version': 2,
    'setupCode': '12345678',
    'shopUrl': 'http://shop.example:140',
  };

  test('accepts a shop setup QR', () {
    final qr = SetupQr.parse(jsonEncode(example));
    expect(qr.setupCode, '12345678');
    expect(qr.shopUrl.toString(), 'http://shop.example:140');
  });

  test('accepts any correctly formatted setup number', () {
    final qr = SetupQr.parse(jsonEncode({...example, 'setupCode': '123456'}));
    expect(qr.setupCode, '123456');
  });

  test('accepts a managed kiosk QR', () {
    final qr = SetupQr.parse(jsonEncode({
      ...example,
      'version': 3,
      'kioskPassword': 'Sample123',
    }));
    expect(qr.kioskPassword, 'Sample123');
    expect(qr.shopUrl.toString(), 'http://shop.example:140');
  });

  test('accepts nine-character new passwords and eight-character existing passwords', () {
    final newPassword = SetupQr.parse(jsonEncode({
      ...example,
      'version': 3,
      'kioskPassword': 'Sample123',
    }));
    final oldPassword = SetupQr.parse(jsonEncode({
      ...example,
      'version': 3,
      'kioskPassword': 'sample12',
    }));
    expect(newPassword.kioskPassword, 'Sample123');
    expect(oldPassword.kioskPassword, 'sample12');
  });

  test('rejects malformed and old activation QR data', () {
    for (final raw in [
      'not json',
      jsonEncode({...example, 'kind': 'other'}),
      jsonEncode({...example, 'version': 1}),
      jsonEncode({...example, 'setupCode': 'abc123'}),
      jsonEncode({...example, 'setupCode': '123'}),
      jsonEncode({...example, 'shopUrl': 'http://shop:140/other'}),
      jsonEncode({...example, 'shopUrl': 'http://user:pass@shop:140'}),
      jsonEncode({...example, 'shopUrl': 'javascript:alert(1)'}),
      jsonEncode({...example, 'version': 3}),
      jsonEncode({...example, 'version': 3, 'kioskPassword': 'short'}),
      jsonEncode({...example, 'version': 3, 'kioskPassword': List.filled(65, 'x').join()}),
    ]) {
      expect(() => SetupQr.parse(raw), throwsFormatException);
    }
  });

  test('checks only the shop URL before saving', () async {
    final events = <String>[];
    final flow = SetupQrFlow(
      checkShop: (url) async {
        events.add('check $url');
        return true;
      },
      saveConfiguration: (url) async => events.add('save $url'),
    );
    await flow.run(SetupQr.parse(jsonEncode(example)));
    expect(events, [
      'check http://shop.example:140',
      'save http://shop.example:140',
    ]);
  });

  test('does not save when shop verification fails', () async {
    var saved = false;
    final flow = SetupQrFlow(
      checkShop: (_) async => false,
      saveConfiguration: (_) async => saved = true,
    );
    await expectLater(flow.run(SetupQr.parse(jsonEncode(example))),
        throwsA(isA<SetupQrException>()));
    expect(saved, isFalse);
  });
}
