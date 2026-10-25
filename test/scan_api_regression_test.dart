import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/core/network/api_service.dart';
import 'package:netpospricechecker/core/network/object_convertor.dart';
import 'package:netpospricechecker/models/product_details.dart';
import 'package:netpospricechecker/view_models/price_checker_view_model.dart';
import 'package:netpospricechecker/core/utils/scan_diagnostics.dart';

class _QuietPriceChecker extends PriceCheckerViewModel {
  _QuietPriceChecker(http.Client client) : super(apiClient: client);
  @override
  Future<void> configureTts() async {}
  @override
  void speakText(String text) {}
}

const actualItem =
    '{"Barcode":"04051806","Name":"1310105 M&M MINI TUBE 30.6grm","Sp":0.375,"TaxRate":5.000,"Description":null}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;
  final models = <PriceCheckerViewModel>[];
  setUp(() async {
    storage = await Directory.systemTemp.createTemp('networld-scan-api-');
    Hive.init(storage.path);
    await Hive.openBox(HiveBoxes.urlBox);
    await Hive.box(HiveBoxes.urlBox).put(HiveBoxes.urlBoxKey, 'http://shop:99');
  });
  tearDown(() async {
    for (final model in models) {
      model.dispose();
    }
    models.clear();
    await Hive.close();
    await storage.delete(recursive: true);
  });
  test(
      'Exact Oman response displays price before stock and preserves leading zero',
      () async {
    final stock = Completer<http.Response>();
    final client = MockClient((request) async {
      if (request.url.path.contains('/ItemDetails/')) return stock.future;
      expect(request.url.toString(), 'http://shop:99/api/Main/04051806');
      return http.Response(actualItem, 200);
    });
    final model = _QuietPriceChecker(client)..decimalState = '3';
    models.add(model);
    await model.checkPrice('04051806');
    expect(model.barcode, '04051806');
    expect(ScanDiagnostics.details['lastScanBarcode'], '04051806');
    expect(ScanDiagnostics.details['lastScanLength'], '8');
    expect(ScanDiagnostics.details['lastScanStatus'], 'HTTP 200');
    expect(model.productName, '1310105 M&M MINI TUBE 30.6grm');
    expect(model.price, '0.375');
    expect(model.description, '');
    expect(model.productDetails, isNotNull);
    stock.complete(
        http.Response('{"message":"Stock service unavailable"}', 500));
    await Future<void>.delayed(Duration.zero);
    expect(model.price, '0.375');
    expect(model.productDetails, isNotNull);
    expect(model.stockDetails.stock, isNull);
    client.close();
  });
  test('Older double JSON items and stock remain supported', () async {
    final client = MockClient((request) async => request.url.path
            .contains('/ItemDetails/')
        ? http.Response(
            jsonEncode(jsonEncode({'Stock': 8, 'RackNo': 'A', 'ShelfNo': 'B'})),
            200)
        : http.Response(jsonEncode(actualItem), 200));
    final model = _QuietPriceChecker(client)..decimalState = '3';
    models.add(model);
    await model.checkPrice('04051806');
    await Future<void>.delayed(Duration.zero);
    expect(model.price, '0.375');
    expect(model.stockDetails.stock, 8);
    client.close();
  });
  test('Late stock from previous scan cannot replace current item stock',
      () async {
    final previousStock = Completer<http.Response>();
    final client = MockClient((request) async {
      if (request.url.path.contains('/ItemDetails/')) {
        if (request.url.path.endsWith('04051806')) return previousStock.future;
        return http.Response('{"Stock":5}', 200);
      }
      return http.Response(actualItem, 200);
    });
    final model = _QuietPriceChecker(client);
    models.add(model);
    await model.checkPrice('04051806');
    await model.checkPrice('00000002');
    await Future<void>.delayed(Duration.zero);
    previousStock.complete(http.Response('{"Stock":999}', 200));
    await Future<void>.delayed(Duration.zero);
    expect(model.barcode, '00000002');
    expect(model.stockDetails.stock, 5);
    client.close();
  });
  test('HTTP server errors retain status and message instead of item-not-found',
      () async {
    final client = MockClient(
        (_) async => http.Response('{"message":"Database unavailable"}', 500));
    final result = await APIService.callGetRequest(
        'http://shop:99/api/Main/04051806', CreateObject.priceChecker,
        isPriceCheckerUrl: true, client: client);
    expect(result, contains('HTTP 500'));
    expect(result, contains('Database unavailable'));
    client.close();
  });
  test('Barcodes remain text through lookup, response and display', () async {
    for (final code in [
      '04051806',
      '000123',
      '0AB001C9',
      'AbC001x',
      '001AB009'
    ]) {
      final client = MockClient((request) async {
        if (request.url.path.contains('/ItemDetails/')) {
          return http.Response('null', 404);
        }
        expect(request.url.pathSegments.last, code);
        return http.Response(
            jsonEncode({'Barcode': code, 'Name': 'Item', 'Sp': 1}), 200);
      });
      final model = _QuietPriceChecker(client);
      models.add(model);
      await model.checkPrice(code);
      await Future<void>.delayed(Duration.zero);
      expect(model.barcode, code);
      expect(model.productDetails?.barcode, code);
      expect(ScanDiagnostics.details['lastScanBarcode'], code);
      client.close();
    }
  });
  test('A genuine HTTP 404 still returns item-not-found result', () async {
    final client = MockClient((_) async => http.Response('Not found', 404));
    expect(
        await APIService.callGetRequest(
            'http://shop:99/api/Main/missing', CreateObject.priceChecker,
            isPriceCheckerUrl: true, client: client),
        isNull);
    client.close();
  });
  test('Product prices accept integer, decimal and numeric-string API values',
      () {
    for (final value in [1, 0.375, '0.375']) {
      final item = ProductDetails.fromJson(
          {'Barcode': '04051806', 'Name': 'Item', 'Sp': value});
      expect(item.salesPrice, isA<double>());
    }
  });
}
