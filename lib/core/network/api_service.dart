import 'dart:convert';
import 'dart:async';
import 'api_payload.dart';

import 'package:http/http.dart' as http;
import 'package:netpospricechecker/core/network/object_convertor.dart';

class APIService {
  static Future<dynamic> callGetRequest(
    String requestUrl,
    String modelName, {
    bool isPriceCheckerUrl = false,
    bool isValidationUrl = false,
    http.Client? client,
    void Function(int status, String body)? onResponse,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient.get(Uri.parse(requestUrl), headers: {
        'Content-type': 'application/json',
        'Accept': 'application/json',
      }).timeout(timeout);
      onResponse?.call(response.statusCode,
          utf8.decode(response.bodyBytes, allowMalformed: true));
      final data = decodeApiPayload(
          utf8.decode(response.bodyBytes, allowMalformed: true));
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200 && response.statusCode != 201) {
        final detail = data is Map
            ? (data['message'] ??
                data['Message'] ??
                data['error'] ??
                data['ExceptionMessage'] ??
                data)
            : data;
        return 'Server error (HTTP ${response.statusCode}): $detail';
      }
      if (data == null) return null;
      if (data is String) return data;
      if (modelName == CreateObject.priceChecker &&
          (data is! Map || data['Name'] == null || data['Sp'] == null)) {
        return data is Map ? (data['message'] ?? data['Message']) : null;
      }
      return CreateObject.getObject(data, modelName);
    } on TimeoutException {
      return 'The shop server did not respond in time. Check its IP, port and network connection.';
    } catch (error) {
      return 'Unable to read the shop server response: $error';
    } finally {
      if (client == null) requestClient.close();
    }
  }

  static Future<dynamic> callPostRequest(String requestUrl, String modelName,
      {Map<String, dynamic>? body}) async {
    try {
      var url = Uri.parse(requestUrl);

      var header = {
        'Content-type': 'application/json',
        'Accept': '*/*',
      };
      final response = await http
          .post(url, headers: header, body: json.encode(body))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 500) {
        var jsonResponse = jsonDecode(response.body);
        return CreateObject.getObject(jsonResponse, modelName);
        //   var jsonDataString = response.body.toString();
        // if (!isPriceCheckerUrl) {
        //   var jsonResponse = jsonDecode(response.body);
        //   return CreateObject.getObject(jsonResponse, modelName);
        // } else if (isValidationUrl) {
        //   var jsonResponse = jsonDecode(response.body);
        //   return CreateObject.getObject(jsonResponse, modelName);
        // } else {
        //   var jsonResponse = jsonDecode(jsonDecode(response.body));
        //   return CreateObject.getObject(jsonResponse, modelName);
        // }
      }
    } catch (e) {
      return "Sorry the server is temporarily unavailable";
    }
  }
}
