import 'dart:developer';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/core/network/api_service.dart';
import 'package:netpospricechecker/core/network/api_urls.dart';
import 'package:netpospricechecker/core/network/object_convertor.dart';
import 'package:netpospricechecker/core/utils/toast_utility.dart';
import 'package:netpospricechecker/core/utils/utility.dart';
import 'package:netpospricechecker/models/user_info_model.dart';
import 'package:netpospricechecker/models/result_model.dart';
import 'package:package_info_plus/package_info_plus.dart';

class UserValidationViewModel extends ChangeNotifier {
  UserValidationViewModel({http.Client? apiClient}) : _apiClient = apiClient;

  final http.Client? _apiClient;
  bool _isLoading = false;
  bool isSendRequestEnabled = true;
  bool isFetchKeyEnabled = false;
  String companyNameState = "";
  void setLoading(bool isLoading) {
    _isLoading = isLoading;
    notifyListeners();
  }

  void setSendRequestButton(bool enabled) {
    isSendRequestEnabled = enabled;
    notifyListeners();
  }

  void setSendFetchKeyButton(bool enabled) {
    isFetchKeyEnabled = enabled;
    notifyListeners();
  }

  bool get isLoading => _isLoading;
  bool validateDoubleTapNavigation(String companyCode, String companyName) {
    DateTime now = DateTime.now();
    String currentDay = now.day.toString().padLeft(2, '0');
    String currentMonth = (now.month + 1).toString().padLeft(2, '0');
    String currentYear = now.year.toString().padLeft(2, '0');
    String expectedDate = "$currentYear$currentDay$currentMonth";
    // String nextYear = ((now.year +1)/ 2).toString();
    // String expectedDate = "$currentDay$currentMonth$nextYear";
    if (companyCode.trim() == expectedDate ||
        companyName.trim() == expectedDate) {
      companyNameState = companyName.trim();
      setSendFetchKeyButton(true);
      setSendRequestButton(false);
      return true;
    }
    return false;
  }

  Future<bool> validateUser(
      String customerCode, String companyName, String qrCodeProductKey,
      {bool showLoading = true}) async {
    if (showLoading) setLoading(true);
    String requestUrl = "${ApiUrls.baseUrl}${ApiUrls.companyActivation}";
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    AndroidDeviceInfo androidInfo;
    IosDeviceInfo iosInfo;
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    String lastFourCharacters = Utility.getLastFourCharacters(qrCodeProductKey);
    String productKey = Utility.convertIpAddress(qrCodeProductKey);
    UserDeviceInformation? userDeviceInformation =
        await Utility.getUserDeviceInformation();
    String activationFormatModelNumber = Utility.convertIntoActivationFormat(
        userDeviceInformation!.userDeviceId,
        sdk: userDeviceInformation.deviceSdk);

    Map<String, dynamic> body = {};
    try {
      if (Platform.isAndroid) {
        androidInfo = await deviceInfo.androidInfo;
        body = {
          "custCode": customerCode,
          "custName": companyName,
          "deviceName": "${androidInfo.device}-$lastFourCharacters",
          "modelNo": activationFormatModelNumber,
          "type": "PRICECHEAKER",
          "productKey": productKey,
          "version": packageInfo.version
        };
        // requestUrl =
        //     '${ApiUrls.baseUrl}PriceChecker/$customerCode/$companyName/${androidInfo.device}-$lastFourCharacters/${androidInfo.model}/PRICECHEAKER/$productKey/${packageInfo.version}';
      } else if (Platform.isIOS) {
        iosInfo = await deviceInfo.iosInfo;
        body = {
          "custCode": customerCode,
          "custName": companyName,
          "deviceName": "${iosInfo.name}-$lastFourCharacters",
          "modelNo": activationFormatModelNumber,
          "type": "PRICECHEAKER",
          "productKey": productKey,
          "version": packageInfo.version
        };
        // requestUrl =
        //     '${ApiUrls.baseUrl}PriceChecker/$customerCode/$companyName/${iosInfo.name}-$lastFourCharacters/${iosInfo.model}/PRICECHEAKER/$productKey/${packageInfo.version}';
      }
    } catch (e) {
      print('Error getting device info: $e');
    }
    log(body.toString());
    final dynamic validationModel = await APIService.callPostRequest(
      requestUrl,
      CreateObject.validateModel,
      body: body,
    );

    final accepted =
        validationModel is Result && validationModel.result == true;
    if (accepted) {
      ToastUtility.show("${validationModel.message}, Please fetch your key",
          ToastType.success);
      companyNameState = companyName;
      setSendFetchKeyButton(true);
      setSendRequestButton(false);
    } else {
      ToastUtility.show(
          validationModel is Result
              ? '${validationModel.message ?? "Failed to activate"}'
              : '$validationModel',
          ToastType.error);
    }

    if (showLoading) setLoading(false);
    return accepted;
  }

  Future<bool> fetchKey(String customerCode, String qrCodeProductKey,
      {bool showLoading = true}) async {
    if (showLoading) setLoading(true);
    String requestUrl = "${ApiUrls.baseUrl}${ApiUrls.fetchActivationKey}";
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
    AndroidDeviceInfo androidInfo;
    IosDeviceInfo iosInfo;
    PackageInfo packageInfo = await PackageInfo.fromPlatform();
    String lastFourCharacters = Utility.getLastFourCharacters(qrCodeProductKey);
    String productKey = Utility.convertIpAddress(qrCodeProductKey);
    UserDeviceInformation? userDeviceInformation =
        await Utility.getUserDeviceInformation();
    String activationFormatModelNumber = Utility.convertIntoActivationFormat(
        userDeviceInformation!.userDeviceId,
        sdk: userDeviceInformation.deviceSdk);
    // setLoading(true);
    // String productKey = Utility.convertIpAddress(qrCodeProductKey);

    // String requestUrl =
    //     "${ApiUrls.baseUrl}PriceChecker/$customerCode/$productKey/PRICECHEAKER";
    Map<String, dynamic> body = {};
    try {
      if (Platform.isAndroid) {
        androidInfo = await deviceInfo.androidInfo;
        body = {
          "custCode": customerCode,
          "custName": companyNameState,
          "deviceName": "${androidInfo.device}-$lastFourCharacters",
          "modelNo": activationFormatModelNumber,
          "type": "PRICECHEAKER",
          "productKey": productKey,
          "version": packageInfo.version
        };
        // requestUrl =
        //     '${ApiUrls.baseUrl}PriceChecker/$customerCode/$companyName/${androidInfo.device}-$lastFourCharacters/${androidInfo.model}/PRICECHEAKER/$productKey/${packageInfo.version}';
      } else if (Platform.isIOS) {
        iosInfo = await deviceInfo.iosInfo;
        body = {
          "custCode": customerCode,
          "custName": companyNameState,
          "deviceName": "${iosInfo.name}-$lastFourCharacters",
          "modelNo": activationFormatModelNumber,
          "type": "PRICECHEAKER",
          "productKey": productKey,
          "version": packageInfo.version
        };
        // requestUrl =
        //     '${ApiUrls.baseUrl}PriceChecker/$customerCode/$companyName/${iosInfo.name}-$lastFourCharacters/${iosInfo.model}/PRICECHEAKER/$productKey/${packageInfo.version}';
      }
    } catch (e) {
      print('Error getting device info: $e');
    }
    final dynamic validationModel = await APIService.callPostRequest(
      requestUrl,
      CreateObject.validateModel,
      body: body,
    );
    if (validationModel is Result &&
        validationModel.result == true &&
        validationModel.message is String) {
      ToastUtility.show("Key Fetched", ToastType.success);
      await Hive.box(HiveBoxes.authenticationBox)
          .put(HiveBoxes.authenticationBoxKey, validationModel.message);
      log('Activation key fetched');
      DateTime? expiryDate =
          Utility.calculateExpiryDate(validationModel.message);
      if (expiryDate != null) {
        await Hive.box<String>(HiveBoxes.expiryDateBox)
            .put(HiveBoxes.expiryDateBoxKey, expiryDate.toIso8601String());
      }

      if (showLoading) setLoading(false);
      return true;
    } else {
      ToastUtility.show(
          '${validationModel is Result ? validationModel.message : validationModel} Failed to activate',
          ToastType.error);
      if (showLoading) setLoading(false);
      return false;
    }
  }

  /// Tests a QR-provided shop address without saving it until setup completes.
  Future<bool> checkShopBaseUri(Uri base) async {
    final response = await APIService.callGetRequest(
      base.replace(path: '/api/Main/qas/sw').toString(),
      CreateObject.validateModel,
      isValidationUrl: true,
      client: _apiClient,
    );
    return response is Result && response.result == true;
  }

  Future<bool> validateBaseUrl(String url) async {
    setLoading(true);
    try {
      final requestUrl = "http://$url${ApiUrls.priceCheckerUrl}qas/sw";
      final response = await APIService.callGetRequest(
          requestUrl, CreateObject.validateModel,
          isValidationUrl: true, client: _apiClient);
      if (response is Result && response.result == true) {
        await Hive.box(HiveBoxes.urlBox)
            .put(HiveBoxes.urlBoxKey, "http://$url");
        return true;
      }
      ToastUtility.show("Invalid url", ToastType.error);
      return false;
    } finally {
      setLoading(false);
    }
  }
}
