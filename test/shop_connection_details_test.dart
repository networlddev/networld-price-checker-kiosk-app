import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/core/utils/shop_connection_details.dart';

void main() {
  test('Shows the saved shop IP and explicit port', () {
    expect(shopConnectionDetails('http://192.168.3.246:8087'),
        {'host': '192.168.3.246', 'port': '8087', 'protocol': 'HTTP'});
  });
  test('Shows hostname and HTTPS default port', () {
    expect(shopConnectionDetails('https://shop.example.com'),
        {'host': 'shop.example.com', 'port': '443', 'protocol': 'HTTPS'});
  });
  test('Handles raw host and port from setup', () {
    expect(shopConnectionDetails(' 192.168.1.20:9010 ')['port'], '9010');
  });
  test('Never displays credentials, paths, query values or fragments', () {
    expect(
        shopConnectionDetails(
            'http://user:secret@shop.example.com:8080/private?token=hidden#key'),
        {'host': 'shop.example.com', 'port': '8080', 'protocol': 'HTTP'});
  });
  test('Missing or invalid setup returns no configured connection', () {
    for (final input in [
      null,
      '',
      123,
      'http://',
      'http://shop:99999',
      'ftp://shop:21'
    ]) {
      expect(shopConnectionDetails(input), isEmpty);
    }
  });
}
