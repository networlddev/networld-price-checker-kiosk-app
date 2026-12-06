import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/core/routes_manager.dart';
import 'package:netpospricechecker/view/user_validation_screen.dart';
import 'package:netpospricechecker/view/widgets/setup_qr_button.dart';
import 'package:netpospricechecker/view_models/user_validation_view_model.dart';
import 'package:provider/provider.dart';

void main() {
  const shopUrl = 'http://shop.example:140';
  const setupFields = <String, dynamic>{
    'kind': 'networld-price-checker-setup',
    'version': 2,
    'setupCode': '12345678',
    'shopUrl': shopUrl,
  };
  final setupQr = jsonEncode(setupFields);
  final managedQr = jsonEncode({
    ...setupFields,
    'version': 3,
    'kioskPassword': 'Sample123',
  });

  testWidgets('QR setup choices are visible on the activation screen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => UserValidationViewModel(),
      child: MaterialApp(home: UserValidationScreen()),
    ));
    for (final key in [
      'scan-setup-qr-camera',
      'scan-setup-qr-device',
      'open-kiosk-settings'
    ]) {
      final button = find.byKey(ValueKey(key));
      expect(button, findsOneWidget);
      expect(
          tester.getRect(button).overlaps(const Rect.fromLTWH(0, 0, 360, 640)),
          isTrue);
    }
  });

  testWidgets('device scanner choice focuses QR input and reports bad data',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: SetupQrButton())));
    final scanner = find.byKey(const ValueKey('setup-qr-scanner-input'));
    await tester.tap(find.byKey(const ValueKey('scan-setup-qr-device')));
    await tester.pump();
    expect(find.textContaining('Point the device scanner'), findsOneWidget);
    expect(tester.widget<TextField>(scanner).focusNode!.hasFocus, isTrue);
    await tester.enterText(scanner, 'not a setup QR\n');
    await tester.pump();
    expect(find.text('The setup QR code must contain JSON.'), findsOneWidget);
  });

  testWidgets('verified QR shows success then opens the price checker',
      (tester) async {
    Uri? savedUrl;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SetupQrButton(
          checkShop: (_) async => true,
          saveConfiguration: (url) async => savedUrl = url,
        ),
      ),
      routes: {
        Routes.priceCheckerScreen: (_) =>
            const Scaffold(body: Text('Main price checker')),
      },
    ));
    await tester.enterText(
        find.byKey(const ValueKey('setup-qr-scanner-input')), '$setupQr\n');
    await tester.pump();
    expect(find.textContaining('Verified: $shopUrl'),
        findsOneWidget);
    expect(savedUrl.toString(), shopUrl);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Main price checker'), findsOneWidget);
  });

  testWidgets('device scanner accepts a complete QR without Enter',
      (tester) async {
    Uri? savedUrl;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SetupQrButton(
          checkShop: (_) async => true,
          saveConfiguration: (url) async => savedUrl = url,
        ),
      ),
      routes: {
        Routes.priceCheckerScreen: (_) =>
            const Scaffold(body: Text('Main price checker')),
      },
    ));
    final scanner = find.byKey(const ValueKey('setup-qr-scanner-input'));
    await tester.enterText(scanner, setupQr.substring(0, setupQr.length ~/ 2));
    await tester.pump();
    expect(savedUrl, isNull);
    await tester.enterText(scanner, setupQr);
    await tester.pump();
    expect(savedUrl.toString(), shopUrl);
    expect(find.textContaining('Verified: $shopUrl'),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Main price checker'), findsOneWidget);
  });

  testWidgets(
      'managed QR configures an ordinary device without claiming full kiosk',
      (tester) async {
    const channel = MethodChannel('networld/kiosk');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call.method);
      if (call.method == 'isDeviceOwner') return false;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    Uri? savedUrl;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: SetupQrButton(
        checkShop: (_) async {
          calls.add('checkShop');
          return true;
        },
        saveConfiguration: (url) async {
          calls.add('saveConfiguration');
          savedUrl = url;
        },
      )),
      routes: {
        Routes.priceCheckerScreen: (_) =>
            const Scaffold(body: Text('Main price checker')),
      },
    ));
    final scanner = find.byKey(const ValueKey('setup-qr-scanner-input'));
    await tester.enterText(scanner, '$managedQr\n');
    await tester.pump();
    expect(calls, ['isDeviceOwner', 'checkShop', 'saveConfiguration']);
    expect(savedUrl.toString(), shopUrl);
    expect(find.textContaining('For screen pinning'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Main price checker'), findsOneWidget);
  });

  testWidgets('managed QR checks password before saving and confirms full lock',
      (tester) async {
    const channel = MethodChannel('networld/kiosk');
    final calls = <String>[];
    var passwordMatches = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call.method);
      if (call.method == 'isDeviceOwner') return true;
      if (call.method == 'canEnableFromQr') return passwordMatches;
      if (call.method == 'enableFromQr') return true;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    Uri? savedUrl;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: SetupQrButton(
        checkShop: (_) async {
          calls.add('checkShop');
          return true;
        },
        saveConfiguration: (url) async {
          calls.add('saveConfiguration');
          savedUrl = url;
        },
      )),
      routes: {
        Routes.priceCheckerScreen: (_) =>
            const Scaffold(body: Text('Main price checker')),
      },
    ));
    final scanner = find.byKey(const ValueKey('setup-qr-scanner-input'));
    await tester.enterText(scanner, '$managedQr\n');
    await tester.pump();
    expect(find.textContaining('does not match'), findsOneWidget);
    expect(savedUrl, isNull);
    passwordMatches = true;
    await tester.enterText(scanner, '$managedQr\n');
    await tester.pump();
    expect(calls, [
      'isDeviceOwner',
      'canEnableFromQr',
      'isDeviceOwner',
      'canEnableFromQr',
      'checkShop',
      'saveConfiguration',
      'enableFromQr',
    ]);
    expect(savedUrl.toString(), shopUrl);
    expect(find.textContaining('Managed kiosk enabled'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Main price checker'), findsOneWidget);
  });
}
