import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:netpospricechecker/core/utils/setup_qr.dart';

/// Applies Android Setup Wizard QR settings after the app's storage is ready.
class ProvisioningSetup {
  const ProvisioningSetup({
    required this.checkShop,
    required this.saveConfiguration,
    this.channel = const MethodChannel('networld/provisioning'),
  });

  final Future<bool> Function(Uri) checkShop;
  final Future<void> Function(Uri) saveConfiguration;
  final MethodChannel channel;

  Future<bool> applyPending() async {
    final pending = await channel.invokeMapMethod<String, String>('getPending');
    if (pending == null) return false;
    final qr = SetupQr.parse(jsonEncode({
      'kind': 'networld-price-checker-setup',
      'version': 2,
      'shopUrl': pending['shopUrl'],
      'setupCode': pending['setupCode'],
    }));
    await SetupQrFlow(
      checkShop: checkShop,
      saveConfiguration: saveConfiguration,
    ).run(qr);
    final accepted = await channel.invokeMethod<bool>(
        'markConfigured', {'shopUrl': qr.shopUrl.toString()});
    if (accepted != true) {
      throw const SetupQrException(
          'Android could not finish device setup. Retry.');
    }
    return true;
  }
}
