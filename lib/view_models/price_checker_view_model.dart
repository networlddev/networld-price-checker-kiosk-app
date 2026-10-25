import 'dart:typed_data';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import '../core/utils/scan_diagnostics.dart';
import 'package:hive/hive.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/app_constants/images_paths.dart';
import 'package:netpospricechecker/app_constants/strings.dart';
import 'package:netpospricechecker/core/network/api_service.dart';
import 'package:netpospricechecker/core/network/api_urls.dart';
import 'package:netpospricechecker/core/network/object_convertor.dart';
import 'package:netpospricechecker/core/utils/utility.dart';
import 'package:netpospricechecker/models/company_logo_state_model.dart';
import 'package:netpospricechecker/models/images_model.dart';
import 'package:netpospricechecker/models/product_details.dart';
import 'package:netpospricechecker/models/stock_details.dart';

import '../core/utils/toast_utility.dart';
import '../core/utils/company_logo_controller.dart';

class PriceCheckerViewModel extends ChangeNotifier {
  PriceCheckerViewModel({http.Client? apiClient}) : _apiClient = apiClient;
  final http.Client? _apiClient;
  int _scanGeneration = 0;
  bool _disposed = false;
  bool _isLoading = false;
  ProductDetails? productDetails;
  String productName = "";
  String description = "";
  String barcode = "";
  String price = '';
  StockDetails stockDetails = StockDetails();
  FlutterTts flutterTts = FlutterTts();
  Timer? timer;
  List<Item>? images;
  Timer? imagesTimer;
  bool showImages = false;
  int advertisementIndex = -1;
  bool _idlePaused = false;
  bool imagesFetched = false;
  String status = '0';
  String decimalState = "2";
  bool showReconfigureDialog = false;

  void setLoading(bool isLoading) {
    _isLoading = isLoading;
    notifyListeners();
  }

  bool get isLoading => _isLoading;

  Future<void> refreshData() async {
    await fetchImages(isRefreshed: true);
    clearScannedValue();
  }

  Future<void> fetchImages({bool isRefreshed = false}) async {
    if (!imagesFetched || isRefreshed) {
      var url = Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey);
      try {
        final Images? result = await APIService.callGetRequest(
            "$url${ApiUrls.priceCheckerUrl}GetPriceCheckerImages/1",
            CreateObject.imagesObject) as Images?;

        if (result != null) {
          if (result.item != null) {
            if (result.item!.isNotEmpty) {
              images = result.item;
              notifyListeners();
            }
          }
        }
        imagesFetched = true;
      } catch (e) {
        /* Retain the existing adverts when the server is unavailable. */
      }

      try {
        final CompanyLogoState resultForDecimalState =
            await APIService.callGetRequest(
          "$url${ApiUrls.priceCheckerUrl}ParamDecimalCount",
          CreateObject.companyLogo,
          isPriceCheckerUrl: true,
          isValidationUrl: false,
        );

        if (resultForDecimalState.state != null) {
          decimalState = resultForDecimalState.state!;
        }
      } catch (e) {
        /* Retain the configured decimal precision on a failed refresh. */
      }
    }
  }

  Future<CompanyLogoSnapshot?> readCachedCompanyLogo() async {
    final box = Hive.box(HiveBoxes.urlBox);
    final saved = box.get('company_logo_cache_v1');
    if (saved is! Map ||
        saved['shop'] != box.get(HiveBoxes.urlBoxKey) ||
        saved['source'] is! String) {
      return null;
    }
    final data = saved['bytes'];
    return CompanyLogoSnapshot(saved['source'] as String,
        data is List ? Uint8List.fromList(data.cast<int>()) : null);
  }

  Future<void> saveCachedCompanyLogo(CompanyLogoSnapshot logo) async {
    final box = Hive.box(HiveBoxes.urlBox);
    await box.put('company_logo_cache_v1', {
      'shop': box.get(HiveBoxes.urlBoxKey),
      'source': logo.source,
      'bytes': logo.bytes
    });
  }

  Future<String?> fetchCompanyImageStatus() async {
    var url = Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey);

    final CompanyLogoState resultForCompanyLogo =
        await APIService.callGetRequest(
      "$url${ApiUrls.priceCheckerUrl}ParamNetworldNogo",
      CreateObject.companyLogo,
      isPriceCheckerUrl: true,
      isValidationUrl: false,
    );
    if (resultForCompanyLogo.state != null) {
      if (resultForCompanyLogo.state == "1") {
        return ImagesPath.networldHomePageLogo;
      } else {
        return ImagesPath.getCustomerImagePath();
      }
    }
    return null;
  }

  Future<void> checkPrice(String barcode) async {
    final generation = ++_scanGeneration;
    clearScannedValue();
    final url = Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey);
    final encodedBarcode = Uri.encodeComponent(barcode);
    ScanDiagnostics.begin(
        barcode, "$url${ApiUrls.priceCheckerUrl}$encodedBarcode");
    final result = await APIService.callGetRequest(
        "$url${ApiUrls.priceCheckerUrl}$encodedBarcode",
        CreateObject.priceChecker,
        isPriceCheckerUrl: true,
        client: _apiClient, onResponse: (status, body) {
      if (!_disposed && generation == _scanGeneration) {
        ScanDiagnostics.response(status, body);
      }
    });
    if (_disposed || generation != _scanGeneration) return;
    if (result == null) {
      ToastUtility.show('${AppConstantsStrings.itemNotFound} Barcode: $barcode',
          ToastType.error);
      unawaited(_announce(AppConstantsStrings.itemNotFound, generation));
      return;
    }
    if (result is String) {
      ScanDiagnostics.failure(result);
      ToastUtility.show(result, ToastType.error);
      showReconfigureDialog = true;
      notifyListeners();
      unawaited(_announce(result, generation));
      return;
    }
    if (result is! ProductDetails ||
        result.name == null ||
        result.salesPrice == null ||
        !result.salesPrice!.isFinite) {
      ToastUtility.show(
          'The item response has no valid name or price. Barcode: $barcode',
          ToastType.error);
      return;
    }
    // Publish the valid price before the optional, separate stock request.
    productDetails = result;
    productName = extractName(result.name!) ?? result.name!;
    description = result.description ?? '';
    this.barcode = barcode;
    price =
        Utility.formatPrice(result.salesPrice.toString(), state: decimalState);
    handleBarcodeScan();
    unawaited(_loadStock(
        "$url${ApiUrls.stockDetailsUrl}$encodedBarcode", barcode, generation));
    unawaited(_announce(
        Utility.formatTextToSpeech(result.salesPrice.toString(),
            state: decimalState),
        generation));
  }

  Future<void> _loadStock(
      String url, String scannedBarcode, int generation) async {
    final stock = await APIService.callGetRequest(
        url, CreateObject.stockDetails,
        isPriceCheckerUrl: true,
        client: _apiClient,
        timeout: const Duration(seconds: 5));
    if (_disposed ||
        generation != _scanGeneration ||
        productDetails == null ||
        barcode != scannedBarcode) {
      return;
    }
    if (stock is StockDetails) {
      stockDetails = stock;
      notifyListeners();
    }
  }

  Future<void> _announce(String text, int generation) async {
    try {
      await configureTts().timeout(const Duration(seconds: 3));
      if (!_disposed && generation == _scanGeneration) speakText(text);
    } catch (_) {/* Voice availability must not prevent showing the price. */}
  }

  List<Item> get advertisements => (images ?? <Item>[])
      .where((item) => item.imageUri?.trim().isNotEmpty ?? false)
      .toList();

  void pauseIdleCycle() {
    _idlePaused = true;
    timer?.cancel();
    imagesTimer?.cancel();
  }

  void resumeIdleCycle() {
    _idlePaused = false;
    recordActivity();
  }

  void handleBarcodeScan() {
    showImages = false;
    recordActivity();
    notifyListeners();
  }

  void handleAdsImage(bool hideImages) {
    if (hideImages) showImages = false;
    resumeIdleCycle();
  }

  void recordActivity() {
    timer?.cancel();
    imagesTimer?.cancel();
    if (_idlePaused) return;
    final showingItem =
        !showImages && productDetails != null && barcode.isNotEmpty;
    imagesTimer = Timer(Duration(seconds: showingItem ? 9 : 5), () {
      if (showImages) {
        showImages = false;
        notifyListeners();
      } else {
        final ads = advertisements;
        showImages = ads.isNotEmpty;
        if (showImages) {
          advertisementIndex = (advertisementIndex + 1) % ads.length;
        }
        clearScannedValue();
      }
      recordActivity();
    });
  }

  void clearScannedValue() {
    stockDetails = StockDetails();
    productName = "";
    barcode = "";
    description = "";
    productDetails = null;
    notifyListeners();
  }

  Future<void> configureTts() async {
    await flutterTts.setLanguage('en-us');
    await flutterTts.setSpeechRate(0.0);
    await flutterTts.setVolume(1.0);
  }

  void speakText(String text) async {
    try {
      await flutterTts.speak(text);
    } catch (_) {/* Keep scanning available when voice is unavailable. */}
  }

  void stopSpeaking() async {
    await flutterTts.stop();
  }

  String? extractName(String input) {
    List<String> parts = input.split('|');
    if (parts.isNotEmpty) {
      String name = parts[0].trim();
      return name;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _scanGeneration++;
    timer?.cancel();
    imagesTimer?.cancel();
    super.dispose();
  }
}
