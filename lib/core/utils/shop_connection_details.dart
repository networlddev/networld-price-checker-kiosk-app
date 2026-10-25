/// Read-only values for the authenticated maintenance menu. Never expose URL credentials.
Map<String, String> shopConnectionDetails(Object? saved) {
  if (saved is! String || saved.trim().isEmpty) return const {};
  try {
    final text = saved.trim();
    final uri = Uri.parse(text.contains('://') ? text : 'http://$text');
    if (!['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.port < 1 ||
        uri.port > 65535) {
      return const {};
    }
    return {
      'host': uri.host,
      'port': uri.port.toString(),
      'protocol': uri.scheme.toUpperCase()
    };
  } catch (_) {
    return const {};
  }
}
