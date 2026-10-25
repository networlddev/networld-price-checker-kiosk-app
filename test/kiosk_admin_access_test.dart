import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/view/widgets/kiosk_admin_access.dart';

void main() {
  const channel = MethodChannel('networld/kiosk');
  late int requests;
  setUp(() {
    requests = 0;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'showAdmin');
      requests++;
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> mount(WidgetTester tester) => tester.pumpWidget(
        const MaterialApp(
          home: KioskAdminAccess(child: Scaffold(body: Text('Price'))),
        ),
      );
  Future<void> tapCorner(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.tapAt(const Offset(780, 580));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('Only five corner taps request native authentication',
      (tester) async {
    await mount(tester);
    await tapCorner(tester, 4);
    expect(requests, 0);
    await tapCorner(tester, 1);
    expect(requests, 1);
    await tester.tapAt(const Offset(400, 300));
    await tester.pump();
    expect(requests, 1);
  });

  testWidgets('Old taps expire after three seconds', (tester) async {
    await mount(tester);
    await tapCorner(tester, 4);
    await tester.pump(const Duration(seconds: 3));
    await tapCorner(tester, 1);
    expect(requests, 0);
    await tapCorner(tester, 4);
    expect(requests, 1);
  });

  testWidgets('Larger corner area accepts taps farther from the edge',
      (tester) async {
    await mount(tester);
    for (var i = 0; i < 5; i++) {
      await tester.tapAt(const Offset(700, 500));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(requests, 1);
  });

  testWidgets('Non Android platforms have no hidden service area',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await mount(tester);
      await tapCorner(tester, 5);
      expect(requests, 0);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
