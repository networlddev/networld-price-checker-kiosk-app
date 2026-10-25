import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/view/widgets/price_checker_startup.dart';

void main() {
  testWidgets('Startup draws before storage completes and then opens app',
      (tester) async {
    final storage = Completer<void>();
    await tester.pumpWidget(PriceCheckerStartup(
        initialize: () => storage.future,
        child: const MaterialApp(home: Text('Configured price checker'))));
    expect(find.text('Starting price checker…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Configured price checker'), findsNothing);
    storage.complete();
    await tester.pump();
    expect(find.text('Configured price checker'), findsOneWidget);
  });
  testWidgets(
      'Storage failure leaves a responsive retry screen without clearing data',
      (tester) async {
    var attempts = 0;
    await tester.pumpWidget(PriceCheckerStartup(
        initialize: () async {
          if (++attempts == 1) {
            throw StateError('Storage temporarily unavailable');
          }
        },
        child: const MaterialApp(home: Text('Configured price checker'))));
    await tester.pump();
    expect(find.text('Retry'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.text('Configured price checker'), findsOneWidget);
    expect(attempts, 2);
  });
  testWidgets('Closing startup while storage loads ignores late completion',
      (tester) async {
    final storage = Completer<void>();
    await tester.pumpWidget(PriceCheckerStartup(
        initialize: () => storage.future, child: const SizedBox.shrink()));
    await tester.pumpWidget(const SizedBox.shrink());
    storage.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
