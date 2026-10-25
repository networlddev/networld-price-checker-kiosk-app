/// Latest scan diagnostics, available only through the authenticated native menu.
class ScanDiagnostics {
  static Map<String, String> _last = const {};
  static Map<String, String> get details => Map.of(_last);
  static void begin(String barcode, String url) {
    final parsed = Uri.tryParse(url);
    _last = {
      'lastScanBarcode': barcode,
      'lastScanLength': '${barcode.length}',
      'lastScanUrl': parsed?.replace(userInfo: '').toString() ?? '',
      'lastScanStatus': 'Request started'
    };
  }

  static void response(int status, String body) {
    _last['lastScanStatus'] = 'HTTP $status';
    _last['lastScanResponse'] =
        body.length > 8000 ? '${body.substring(0, 8000)}\n[Truncated]' : body;
  }

  static void failure(String message) {
    _last['lastScanStatus'] = message;
  }
}
