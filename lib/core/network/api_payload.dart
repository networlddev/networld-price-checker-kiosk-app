import 'dart:convert';

/// Shop servers return either an object or a JSON string containing that object.
dynamic decodeApiPayload(String body) {
  dynamic value;
  try {
    value = jsonDecode(body);
  } catch (_) {
    return body;
  }
  if (value is String) {
    try {
      return jsonDecode(value);
    } catch (_) {
      return value;
    }
  }
  return value;
}
