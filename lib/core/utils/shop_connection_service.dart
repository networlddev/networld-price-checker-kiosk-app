import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../network/api_payload.dart';

class ShopConnectionService {
  ShopConnectionService(
      {required this.saveUrl, http.Client Function()? clientFactory})
      : _clientFactory = clientFactory ?? http.Client.new;
  final Future<void> Function(String) saveUrl;
  final http.Client Function() _clientFactory;
  String? _testedUrl;
  DateTime? _testedAt;
  bool _testing = false;

  static Uri address(Map<String, dynamic> values) {
    final host = (values['host'] as String? ?? '').trim();
    final port = int.tryParse('${values['port'] ?? ''}');
    final scheme = (values['protocol'] as String? ?? 'HTTP').toLowerCase();
    if (host.isEmpty ||
        RegExp(r'[\s/@?#]').hasMatch(host) ||
        port == null ||
        port < 1 ||
        port > 65535 ||
        !['http', 'https'].contains(scheme)) {
      throw const FormatException(
          'Enter a host/IP, a port from 1 to 65535, and HTTP or HTTPS.');
    }
    final uri = Uri(scheme: scheme, host: host, port: port);
    if (uri.host.isEmpty) throw const FormatException('Invalid host/IP.');
    return uri;
  }

  Future<Map<String, dynamic>> test(Map<String, dynamic> values) async {
    if (_testing) {
      return {'ok': false, 'message': 'A connection test is already running.'};
    }
    _testing = true;
    _testedUrl = null;
    _testedAt = null;
    http.Client? client;
    try {
      final base = address(values);
      final barcode = (values['barcode'] as String? ?? '1111111').trim();
      if (barcode.isEmpty || barcode.length > 128) {
        throw const FormatException('Enter a test barcode.');
      }
      final target = base.replace(pathSegments: ['api', 'Main', barcode]);
      client = _clientFactory();
      final response = await (() async {
        final streamed = await client!.send(http.Request('GET', target)
          ..followRedirects = false
          ..headers['Accept'] = 'application/json'
          ..headers['Content-type'] = 'application/json');
        final bytes = <int>[];
        await for (final chunk in streamed.stream) {
          if (bytes.length + chunk.length > 128 * 1024) {
            throw const FormatException('Server response exceeds 128 KB.');
          }
          bytes.addAll(chunk);
        }
        return http.Response.bytes(bytes, streamed.statusCode);
      })()
          .timeout(const Duration(seconds: 10));
      final raw = utf8.decode(response.bodyBytes, allowMalformed: true);
      final data = decodeApiPayload(raw);
      final display = data is Map || data is List
          ? const JsonEncoder.withIndent('  ').convert(data)
          : '$data';
      final price = data is Map ? num.tryParse('${data['Sp']}') : null;
      final itemReturned = data is Map &&
          data['Name'] is String &&
          (data['Name'] as String).trim().isNotEmpty &&
          price != null &&
          price.isFinite;
      final ok = (response.statusCode == 200 || response.statusCode == 201) &&
          itemReturned;
      String message;
      if (ok) {
        _testedUrl = base.toString();
        _testedAt = DateTime.now();
        message = 'Success: barcode $barcode returned an item and price.';
      } else {
        final serverMessage = data is Map
            ? (data['message'] ??
                data['Message'] ??
                data['error'] ??
                data['Error'] ??
                data['ExceptionMessage'])
            : data;
        message =
            'Failed (HTTP ${response.statusCode}): ${serverMessage ?? 'No valid item and price returned for barcode $barcode.'}';
      }
      return {
        'ok': ok,
        'url': base.toString(),
        'statusCode': response.statusCode,
        'message': message,
        'response': display.length > 8000
            ? '${display.substring(0, 8000)}\n[Response truncated]'
            : display
      };
    } on TimeoutException {
      return {
        'ok': false,
        'message':
            'Timed out after 10 seconds. Check the server IP, port and network connection.'
      };
    } catch (error) {
      return {'ok': false, 'message': 'Connection test failed: $error'};
    } finally {
      client?.close();
      _testing = false;
    }
  }

  Future<String> save(Map<String, dynamic> values) async {
    final url = address(values).toString();
    if (_testing ||
        url != _testedUrl ||
        _testedAt == null ||
        DateTime.now().difference(_testedAt!) > const Duration(minutes: 5)) {
      throw StateError(
          'Test the current IP and port successfully before saving.');
    }
    await saveUrl(url);
    _testedUrl = null;
    _testedAt = null;
    return url;
  }
}
