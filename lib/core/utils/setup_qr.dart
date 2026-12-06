import 'dart:convert';

/// Versioned data supplied by a technician's setup QR code.
class SetupQr {
  const SetupQr({
    required this.setupCode,
    required this.shopUrl,
    this.kioskPassword,
  });

  /// A technician reference number, not a credential or an activation key.
  final String setupCode;
  final Uri shopUrl;
  final String? kioskPassword;

  static SetupQr parse(String raw) {
    if (raw.length > 4096) {
      throw const FormatException('The setup QR code is too large.');
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw const FormatException('The setup QR code must contain JSON.');
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['kind'] != 'networld-price-checker-setup' ||
        ![2, 3].contains(decoded['version'])) {
      throw const FormatException('This is not a supported setup QR code.');
    }
    String field(String name) {
      final value = decoded[name];
      if (value is! String || value.trim().isEmpty || value.length > 200) {
        throw FormatException('Missing or invalid $name in the setup QR code.');
      }
      return value.trim();
    }

    final code = field('setupCode');
    if (!RegExp(r'^\d{6,12}$').hasMatch(code)) {
      throw const FormatException('setupCode must be a 6–12 digit number.');
    }
    final address = field('shopUrl');
    String? kioskPassword;
    if (decoded['version'] == 3) {
      kioskPassword = field('kioskPassword');
      if (kioskPassword.length < 8 || kioskPassword.length > 64) {
        throw const FormatException(
            'kioskPassword must be 8 to 64 characters.');
      }
    }
    final uri = Uri.tryParse(address);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        !uri.hasPort ||
        uri.port < 1 ||
        uri.port > 65535 ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException(
          'shopUrl must be an HTTP or HTTPS server address with a port.');
    }
    return SetupQr(
        setupCode: code,
        shopUrl: uri.replace(path: '', query: null, fragment: null),
        kioskPassword: kioskPassword);
  }
}

class SetupQrException implements Exception {
  const SetupQrException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Saves the shop configuration only after the URL health check passes.
class SetupQrFlow {
  const SetupQrFlow({
    required this.checkShop,
    required this.saveConfiguration,
  });

  final Future<bool> Function(Uri) checkShop;
  final Future<void> Function(Uri) saveConfiguration;

  Future<void> run(SetupQr qr) async {
    if (!await checkShop(qr.shopUrl)) {
      throw const SetupQrException(
          'The shop server did not pass validation. Check its address and network.');
    }
    await saveConfiguration(qr.shopUrl);
  }
}
