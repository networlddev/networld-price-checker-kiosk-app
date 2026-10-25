import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../app_constants/images_paths.dart';

class CompanyLogoSnapshot {
  const CompanyLogoSnapshot(this.source, [this.bytes]);
  final String source;
  final Uint8List? bytes;
}

/// Keeps the last verified logo while checking the existing shop server.
class CompanyLogoController extends ChangeNotifier {
  CompanyLogoController(
      {required this.resolveSource,
      this.readCache,
      this.saveCache,
      Future<Uint8List> Function(String)? download,
      Future<void> Function(Uint8List)? validate})
      : _download = download ?? downloadLogo,
        _validate = validate ?? validateLogo;
  final Future<String?> Function() resolveSource;
  final Future<CompanyLogoSnapshot?> Function()? readCache;
  final Future<void> Function(CompanyLogoSnapshot)? saveCache;
  final Future<Uint8List> Function(String) _download;
  final Future<void> Function(Uint8List) _validate;
  CompanyLogoSnapshot current =
      const CompanyLogoSnapshot(ImagesPath.networldHomePageLogo);
  bool _busy = false, _disposed = false, _restoring = false;

  Future<void> initialize() async {
    _restoring = true;
    try {
      final saved = await readCache?.call();
      if (saved != null) {
        if (saved.bytes != null) await _validate(saved.bytes!);
        if (!_disposed) {
          current = saved;
          notifyListeners();
        }
      }
    } catch (_) {
      /* A corrupt/missing cache must not prevent startup. */
    } finally {
      _restoring = false;
    }
    if (!_disposed) await refresh();
  }

  Future<void> refresh() async {
    if (_busy || _disposed || _restoring) return;
    _busy = true;
    try {
      final source = await resolveSource().timeout(const Duration(seconds: 6));
      if (source == null || source.isEmpty) return;
      final remote =
          source.startsWith('http://') || source.startsWith('https://');
      final bytes = remote ? await _download(source) : null;
      if (bytes != null) await _validate(bytes);
      if (_disposed ||
          (current.source == source && listEquals(current.bytes, bytes))) {
        return;
      }
      current = CompanyLogoSnapshot(source, bytes);
      notifyListeners();
      try {
        await saveCache?.call(current);
      } catch (_) {/* Keep the valid in-memory logo. */}
    } catch (_) {
      /* Retain the last verified logo during server/network failures. */
    } finally {
      _busy = false;
    }
  }

  static Future<Uint8List> downloadLogo(String source) async {
    const maximumBytes = 2 * 1024 * 1024;
    final client = http.Client();
    try {
      return await (() async {
        final uri = Uri.parse(source);
        // Replacements commonly retain logo1.jpg: bypass both client/proxy caches.
        final target = uri.replace(queryParameters: {
          ...uri.queryParameters,
          '_nw_logo': DateTime.now().millisecondsSinceEpoch.toString()
        });
        final request = http.Request('GET', target)
          ..headers['Cache-Control'] = 'no-cache';
        final response = await client.send(request);
        if (response.statusCode != 200 ||
            (response.contentLength ?? 0) > maximumBytes) {
          throw StateError('Logo unavailable or too large');
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response.stream) {
          if (bytes.length + chunk.length > maximumBytes) {
            throw StateError('Logo too large');
          }
          bytes.add(chunk);
        }
        return bytes.takeBytes();
      })()
          .timeout(const Duration(seconds: 6));
    } finally {
      client.close();
    }
  }

  static Future<void> validateLogo(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes,
        targetWidth: 512, targetHeight: 256, allowUpscaling: false);
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
