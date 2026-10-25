import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/app_constants/images_paths.dart';
import 'package:netpospricechecker/models/product_details.dart';
import 'package:netpospricechecker/models/images_model.dart';
import 'package:netpospricechecker/models/stock_details.dart';
import 'package:netpospricechecker/view/price_checker_screen.dart';
import 'package:netpospricechecker/view/widgets/price_checker_dashboard.dart';
import 'package:netpospricechecker/view/widgets/stock_information_dialog.dart';
import 'package:netpospricechecker/view_models/price_checker_view_model.dart';
import 'package:provider/provider.dart';

const capture = bool.fromEnvironment('CAPTURE_DEMO');

class _FakePriceChecker extends PriceCheckerViewModel {
  final List<String> scans = [];
  @override
  Future<void> fetchImages({bool isRefreshed = false}) async {
    imagesFetched = true;
  }

  @override
  Future<String?> fetchCompanyImageStatus() async =>
      ImagesPath.customerLogoImage;
  @override
  Future<void> checkPrice(String value) async {
    scans.add(value);
    barcode = value;
    price = '123.45';
    productName = 'Premium basmati rice 5 kg';
    description = 'Quality selected for your everyday shopping.';
    productDetails =
        ProductDetails(barcode: value, name: productName, salesPrice: 123.45);
    stockDetails = StockDetails(stock: 42, rackNo: 'A-03', shelfNo: 'B-02');
    handleBarcodeScan();
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (capture && File(r'C:\Windows\Fonts\arial.ttf').existsSync()) {
      final loader = FontLoader('DemoPreview');
      loader.addFont(File(r'C:\Windows\Fonts\arial.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)));
      loader.addFont(File(r'C:\Windows\Fonts\arialbd.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)));
      await loader.load();
      final icons = FontLoader('MaterialIcons');
      icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    }
  });
  Future<void> configure(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> cacheArt(WidgetTester tester) async {
    final context = tester.element(find.byType(PriceCheckerDashboard));
    await tester.runAsync(() async {
      await precacheImage(
          const AssetImage('assets/price_checker/scan_hands_0.png'), context);
      await precacheImage(
          const AssetImage(ImagesPath.customerLogoImage), context);
    });
    await tester.pump(const Duration(milliseconds: 450));
  }

  Widget app(Widget child, {double textScale = 1}) => MaterialApp(
        theme: ThemeData(
            useMaterial3: true, fontFamily: capture ? 'DemoPreview' : null),
        builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: inner!),
        home:
            RepaintBoundary(key: const ValueKey('demo-capture'), child: child),
      );
  Future<void> snapshot(WidgetTester tester, String name) async {
    if (capture) {
      await expectLater(find.byKey(const ValueKey('demo-capture')),
          matchesGoldenFile('previews/$name.png'));
    }
  }

  for (final size in [
    const Size(1280, 800),
    const Size(1024, 600),
    const Size(800, 480),
    const Size(640, 360),
    const Size(600, 1024),
    const Size(360, 640)
  ]) {
    for (final product in [false, true]) {
      testWidgets(
          'Responsive ${size.width.toInt()}x${size.height.toInt()} ${product ? 'product' : 'idle'}',
          (tester) async {
        await configure(tester, size);
        await tester.pumpWidget(app(Scaffold(
            body: PriceCheckerDashboard(
          logo: Image.asset(ImagesPath.customerLogoImage, fit: BoxFit.contain),
          onShowStock: () {},
          hasProduct: product,
          productName: 'Premium basmati rice 5 kg',
          description: 'Quality selected for your everyday shopping.',
          barcode: '6291234567890',
          price: '123.45',
        ))));
        await cacheArt(tester);
        expect(tester.takeException(), isNull);
        final visibleResult =
            find.text(product ? '123.45' : 'Scan barcode here');
        expect(visibleResult, findsOneWidget);
        expect(
            tester.getRect(visibleResult).overlaps(Offset.zero & size), isTrue,
            reason:
                'The price or scanner prompt must be visible without scrolling.');
        await snapshot(tester,
            '${product ? 'product' : 'idle'}-${size.width.toInt()}x${size.height.toInt()}');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  testWidgets(
      'Scanner submits to the existing model and stock remains accessible',
      (tester) async {
    await configure(tester, const Size(1024, 600));
    final model = _FakePriceChecker();
    await tester.pumpWidget(app(
        ChangeNotifierProvider<PriceCheckerViewModel>.value(
            value: model, child: const PriceCheckerScreen())));
    await cacheArt(tester);
    // A fresh device has no stock yet: the logo shortcut must still be safe.
    await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('company-logo'))) +
            const Offset(30, 24));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('company-logo'))) +
            const Offset(30, 24));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Null'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
        find.byKey(const ValueKey('barcode-input')), '6291234567890\n');
    await tester.pump(const Duration(milliseconds: 450));
    expect(model.scans, ['6291234567890']);
    expect(find.text('123.45'), findsOneWidget);
    await tester.tap(find.text('Item information'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('42'), findsOneWidget);
    expect(find.text('A-03'), findsOneWidget);
    expect(find.text('B-02'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('price-stock-access')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const ValueKey('price-stock-access')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('42'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Scan barcode here'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });
  testWidgets(
      'Full-screen ads alternate with home and scans restart five seconds',
      (tester) async {
    await configure(tester, const Size(1024, 600));
    final model = _FakePriceChecker()
      ..images = [
        Item(imageUri: 'https://example.invalid/first.png'),
        Item(imageUri: 'https://example.invalid/second.png'),
      ];
    await tester.pumpWidget(app(
        ChangeNotifierProvider<PriceCheckerViewModel>.value(
            value: model, child: const PriceCheckerScreen())));
    await tester.pump(const Duration(seconds: 4));
    final scannerBeforeAd = tester.state(find.byType(EditableText));
    expect(
        find.byKey(const ValueKey('fullscreen-advertisement')), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    final ad = find.byKey(const ValueKey('fullscreen-advertisement'));
    expect(ad, findsOneWidget);
    expect(tester.getSize(ad), const Size(1024, 600));
    expect(
        tester
            .widget<Image>(
                find.descendant(of: ad, matching: find.byType(Image)).first)
            .fit,
        BoxFit.fill,
        reason: 'Advertisements must stretch edge to edge without side gaps.');
    expect(model.advertisementIndex, 0);
    expect(tester.state(find.byType(EditableText)), same(scannerBeforeAd),
        reason: 'The scanner input must survive inserting the ad layer.');
    await tester.pump(const Duration(seconds: 5));
    expect(ad, findsNothing);
    expect(tester.state(find.byType(EditableText)), same(scannerBeforeAd));
    await tester.pump(const Duration(seconds: 5));
    expect(ad, findsOneWidget);
    expect(model.advertisementIndex, 1);
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue);
    tester.testTextInput.enterText('6291234567890\n');
    await tester.pump();
    expect(ad, findsNothing);
    expect(find.text('123.45'), findsOneWidget);
    final card = find.byKey(const ValueKey('product-price-card'));
    expect(find.descendant(of: card, matching: find.text(model.productName)),
        findsOneWidget);
    expect(find.descendant(of: card, matching: find.text(model.description)),
        findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    expect(ad, findsNothing);
    expect(find.text('123.45'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(ad, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(ad, findsNothing);
    expect(find.text('123.45'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });
  testWidgets('Scanner retains leading zero and alphanumeric prefixes',
      (tester) async {
    await configure(tester, const Size(1024, 600));
    final model = _FakePriceChecker();
    await tester.pumpWidget(app(
        ChangeNotifierProvider<PriceCheckerViewModel>.value(
            value: model, child: const PriceCheckerScreen())));
    for (final code in ['04051806', '0AB001C9', 'AbC001x']) {
      await tester.enterText(
          find.byKey(const ValueKey('barcode-input')), '$code\n');
      await tester.pump(const Duration(milliseconds: 400));
      expect(model.scans.last, code);
      expect(model.barcode, code);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });
  testWidgets('Stock dialog fits a small portrait device and long rack names',
      (tester) async {
    await configure(tester, const Size(360, 640));
    await tester.pumpWidget(app(Scaffold(
        body: StockInformationDialog(
            stock: StockDetails(
                stock: 123456,
                rackNo: 'Rack A-03 / extended location',
                shelfNo: 'B-02')))));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('123456'), findsOneWidget);
    await snapshot(tester, 'stock-360x640');
  });
  for (final stock in [null, 0, -5, '', 'unavailable']) {
    testWidgets('Nonpositive stock $stock uses upstream Null display',
        (tester) async {
      await tester.pumpWidget(app(Scaffold(
          body: StockInformationDialog(
              stock: StockDetails(stock: stock, rackNo: 'A', shelfNo: 'B')))));
      expect(find.text('Null'), findsOneWidget);
    });
  }
  testWidgets('Long product names and larger text remain readable',
      (tester) async {
    await configure(tester, const Size(800, 480));
    await tester.pumpWidget(app(
        Scaffold(
            body: PriceCheckerDashboard(
          logo: Image.asset(ImagesPath.customerLogoImage, fit: BoxFit.contain),
          onShowStock: () {},
          hasProduct: true,
          productName:
              'Premium extra long product name / منتج عالي الجودة متعدد الأحجام',
          description:
              'A long description that must remain inside the available screen area.',
          barcode: '6291234567890',
          price: '1234567.890',
        )),
        textScale: 1.5));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
