import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/view_models/user_validation_view_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('PonnamKarthik/fluttertoast'),
            (_) async => true);
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('PonnamKarthik/fluttertoast'), null);
  });

  setUp(() async {
    storage = await Directory.systemTemp.createTemp('networld-url-validation-');
    Hive.init(storage.path);
    await Hive.openBox(HiveBoxes.urlBox);
    await Hive.box(HiveBoxes.urlBox)
        .put(HiveBoxes.urlBoxKey, 'http://existing-shop:8080');
  });

  tearDown(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  test('A successful health response saves the shop address', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), 'http://new-shop:9090/api/Main/qas/sw');
      return http.Response('{"result":true,"message":"OK"}', 200);
    });
    final model = UserValidationViewModel(apiClient: client);

    expect(await model.validateBaseUrl('new-shop:9090'), isTrue);
    expect(Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey),
        'http://new-shop:9090');
    expect(model.isLoading, isFalse);

    model.dispose();
    client.close();
  });

  test('An unsuccessful health response keeps the existing address', () async {
    final client = MockClient((_) async =>
        http.Response('{"result":false,"message":"Unavailable"}', 200));
    final model = UserValidationViewModel(apiClient: client);

    expect(await model.validateBaseUrl('new-shop:9090'), isFalse);
    expect(Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey),
        'http://existing-shop:8080');
    expect(model.isLoading, isFalse);

    model.dispose();
    client.close();
  });

  test('HTTP errors and connection failures do not save the address', () async {
    final client = MockClient(
        (_) async => http.Response('{"message":"Server unavailable"}', 500));
    final model = UserValidationViewModel(apiClient: client);

    expect(await model.validateBaseUrl('new-shop:9090'), isFalse);
    expect(Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey),
        'http://existing-shop:8080');
    expect(model.isLoading, isFalse);

    model.dispose();
    client.close();

    final offlineClient = MockClient(
        (_) async => throw http.ClientException('Connection refused'));
    final offlineModel = UserValidationViewModel(apiClient: offlineClient);
    expect(await offlineModel.validateBaseUrl('new-shop:9090'), isFalse);
    expect(Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey),
        'http://existing-shop:8080');
    expect(offlineModel.isLoading, isFalse);
    offlineModel.dispose();
    offlineClient.close();
  });
}
