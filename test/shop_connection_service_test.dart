import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:netpospricechecker/core/utils/shop_connection_service.dart';

void main() {
  final values = <String, dynamic>{
    'host': '192.168.1.20',
    'port': '8080',
    'protocol': 'HTTP'
  };
  final item = {'Barcode': '1111111', 'Name': 'Test item', 'Sp': 12.5};
  test('Test requests the specified barcode and does not save until confirmed',
      () async {
    String? saved;
    final service = ShopConnectionService(
        saveUrl: (url) async {
          saved = url;
        },
        clientFactory: () => MockClient((request) async {
              expect(request.url.toString(),
                  'http://192.168.1.20:8080/api/Main/1111111');
              return http.Response(jsonEncode(item), 200);
            }));
    final result = await service.test(values);
    expect(result['ok'], isTrue);
    expect(result['response'], contains('Test item'));
    expect(saved, isNull);
    await service.save(values);
    expect(saved, 'http://192.168.1.20:8080');
  });
  test('Supports existing API double-encoded JSON response', () async {
    final service = ShopConnectionService(
        saveUrl: (_) async {},
        clientFactory: () => MockClient(
            (_) async => http.Response(jsonEncode(jsonEncode(item)), 200)));
    expect((await service.test(values))['ok'], isTrue);
  });
  test('Custom diagnostic barcode keeps leading zeros', () async {
    final service = ShopConnectionService(
        saveUrl: (_) async {},
        clientFactory: () => MockClient((request) async {
              expect(request.url.pathSegments.last, '04051806');
              return http.Response(
                  jsonEncode(
                      {'Barcode': '04051806', 'Name': 'Item', 'Sp': 0.375}),
                  200);
            }));
    expect(
        (await service.test({...values, 'barcode': '04051806'}))['ok'], isTrue);
  });
  test('HTTP error exposes server message and cannot replace saved connection',
      () async {
    var saved = 'http://old-shop:8000';
    final service = ShopConnectionService(
        saveUrl: (url) async {
          saved = url;
        },
        clientFactory: () => MockClient((_) async =>
            http.Response('{"message":"Database unavailable"}', 500)));
    final result = await service.test(values);
    expect(result['ok'], isFalse);
    expect(result['message'], contains('Database unavailable'));
    expect(result['statusCode'], 500);
    await expectLater(service.save(values), throwsStateError);
    expect(saved, 'http://old-shop:8000');
  });
  test('HTTP 200 without an item cannot enable Save', () async {
    final service = ShopConnectionService(
        saveUrl: (_) async {},
        clientFactory: () =>
            MockClient((_) async => http.Response('null', 200)));
    expect((await service.test(values))['ok'], isFalse);
    await expectLater(service.save(values), throwsStateError);
  });
  test('Changed IP or port needs a new successful test', () async {
    final service = ShopConnectionService(
        saveUrl: (_) async {},
        clientFactory: () =>
            MockClient((_) async => http.Response(jsonEncode(item), 200)));
    await service.test(values);
    await expectLater(
        service.save({...values, 'port': '9090'}), throwsStateError);
    await expectLater(
        service.save({...values, 'host': '192.168.1.21'}), throwsStateError);
  });
  test('Network error displays its cause without saving', () async {
    final service = ShopConnectionService(
        saveUrl: (_) async {},
        clientFactory: () => MockClient(
            (_) async => throw http.ClientException('Connection refused')));
    final result = await service.test(values);
    expect(result['ok'], isFalse);
    expect(result['message'], contains('Connection refused'));
    await expectLater(service.save(values), throwsStateError);
  });
  test('Invalid port is rejected before calling API or saving', () async {
    final service = ShopConnectionService(
        saveUrl: (_) async {},
        clientFactory: () {
          fail('Invalid connection must not send a network request');
        });
    expect((await service.test({...values, 'port': '70000'}))['ok'], isFalse);
  });
}
