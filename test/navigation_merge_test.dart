import 'dart:io';
import 'dart:typed_data';
import 'package:netpospricechecker/core/utils/company_logo_controller.dart';
import 'package:netpospricechecker/view_models/price_checker_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/core/utils/navigation_check_utilty.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('price-checker-routing-');
    Hive.init(directory.path);
    await Hive.openBox(HiveBoxes.authenticationBox);
    await Hive.openBox(HiveBoxes.urlBox);
    await Hive.openBox<String>(HiveBoxes.expiryDateBox);
  });
  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });
  test('Logo cache survives restart and is isolated by shop address', () async {
    final box = Hive.box(HiveBoxes.urlBox);
    await box.put(HiveBoxes.urlBoxKey, 'http://shop-one:8080');
    final model = PriceCheckerViewModel();
    await model.saveCachedCompanyLogo(CompanyLogoSnapshot(
        'http://shop-one:8080/logo1.jpg', Uint8List.fromList([1, 2, 3])));
    await Hive.close();
    await Hive.openBox(HiveBoxes.urlBox);
    expect((await model.readCachedCompanyLogo())?.bytes, [1, 2, 3]);
    await Hive.box(HiveBoxes.urlBox)
        .put(HiveBoxes.urlBoxKey, 'http://shop-two:8080');
    expect(await model.readCachedCompanyLogo(), isNull);
    model.dispose();
  });
  test('Existing activated installation still opens without new flag',
      () async {
    await Hive.box(HiveBoxes.authenticationBox)
        .put(HiveBoxes.authenticationBoxKey, 'test-key');
    await Hive.box(HiveBoxes.urlBox)
        .put(HiveBoxes.urlBoxKey, 'http://shop:8080');
    await Hive.box<String>(HiveBoxes.expiryDateBox).put(
        HiveBoxes.expiryDateBoxKey,
        DateTime.now().add(const Duration(days: 1)).toIso8601String());
    expect(
        NavigationCheckUtility.getNavigationPage(), Pages.priceCheckerScreen);
  });
  test('Saved configuration remains usable after activation expiry', () async {
    await Hive.box(HiveBoxes.authenticationBox)
        .put(HiveBoxes.isConfiguredKey, true);
    await Hive.box(HiveBoxes.urlBox)
        .put(HiveBoxes.urlBoxKey, 'http://shop:8080');
    expect(
        NavigationCheckUtility.getNavigationPage(), Pages.priceCheckerScreen);
  });
  test('Reconfiguration cannot use a stale URL from authentication box',
      () async {
    await Hive.box(HiveBoxes.authenticationBox).putAll(
        {HiveBoxes.isConfiguredKey: true, HiveBoxes.urlBoxKey: 'shop:8080'});
    expect(
        NavigationCheckUtility.getNavigationPage(), Pages.userValidationScreen);
  });
}
