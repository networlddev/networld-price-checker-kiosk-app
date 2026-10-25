import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:netpospricechecker/app_constants/images_paths.dart';
import 'package:netpospricechecker/core/utils/company_logo_controller.dart';

void main() {
  test('Same URL replacement changes image bytes and saves latest logo',
      () async {
    var version = 1;
    CompanyLogoSnapshot? saved;
    final controller = CompanyLogoController(
        resolveSource: () async => 'http://shop/logo1.jpg',
        download: (_) async => Uint8List.fromList([version]),
        validate: (_) async {},
        saveCache: (value) async {
          saved = value;
        });
    await controller.initialize();
    expect(controller.current.bytes, [1]);
    version = 2;
    await controller.refresh();
    expect(controller.current.bytes, [2]);
    expect(saved?.bytes, [2]);
    controller.dispose();
  });
  test('Offline startup preserves last verified customer logo', () async {
    final controller = CompanyLogoController(
        resolveSource: () async => throw StateError('offline'),
        readCache: () async => CompanyLogoSnapshot(
            'http://shop/logo1.jpg', Uint8List.fromList([3])),
        validate: (_) async {});
    await controller.initialize();
    expect(controller.current.bytes, [3]);
    controller.dispose();
  });
  test('Broken image response preserves working logo without another write',
      () async {
    var broken = false;
    var writes = 0;
    final controller = CompanyLogoController(
        resolveSource: () async => 'http://shop/logo1.jpg',
        download: (_) async => Uint8List.fromList([broken ? 0 : 4]),
        validate: (bytes) async {
          if (bytes.first == 0) throw StateError('not an image');
        },
        saveCache: (_) async {
          writes++;
        });
    await controller.initialize();
    broken = true;
    await controller.refresh();
    expect(controller.current.bytes, [4]);
    expect(writes, 1);
    controller.dispose();
  });
  test('Switch to Networld logo drops prior remote image', () async {
    var source = 'http://shop/logo1.jpg';
    final controller = CompanyLogoController(
        resolveSource: () async => source,
        download: (_) async => Uint8List.fromList([1]),
        validate: (_) async {});
    await controller.initialize();
    source = ImagesPath.networldHomePageLogo;
    await controller.refresh();
    expect(controller.current.source, ImagesPath.networldHomePageLogo);
    expect(controller.current.bytes, isNull);
    controller.dispose();
  });
  test('Concurrent refreshes are coalesced and disposal ignores late response',
      () async {
    final response = Completer<String?>();
    var requests = 0;
    final controller = CompanyLogoController(resolveSource: () {
      requests++;
      return response.future;
    });
    final pending = controller.refresh();
    await controller.refresh();
    expect(requests, 1);
    controller.dispose();
    response.complete(ImagesPath.customerLogoImage);
    await pending;
    expect(controller.current.source, ImagesPath.networldHomePageLogo);
  });
}
