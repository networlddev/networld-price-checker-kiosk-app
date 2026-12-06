import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/core/routes_manager.dart';
import 'package:netpospricechecker/core/utils/setup_qr.dart';
import 'package:netpospricechecker/view/widgets/setup_qr_camera_screen.dart';
import 'package:netpospricechecker/view_models/user_validation_view_model.dart';
import 'package:provider/provider.dart';

class SetupQrButton extends StatefulWidget {
  const SetupQrButton({
    super.key,
    this.checkShop,
    this.saveConfiguration,
  });

  final Future<bool> Function(Uri)? checkShop;
  final Future<void> Function(Uri)? saveConfiguration;

  @override
  State<SetupQrButton> createState() => _SetupQrButtonState();
}

class _SetupQrButtonState extends State<SetupQrButton> {
  static const _kioskChannel = MethodChannel('networld/kiosk');
  bool _busy = false;
  String? _message;
  bool _verified = false;
  bool _failed = false;
  final _scannerText = TextEditingController();
  final _scannerFocus = FocusNode(debugLabel: 'Setup QR scanner');
  Timer? _scannerIdleTimer;

  void _scannerChanged(String text) {
    if (_busy || text.isEmpty) return;
    if (text.contains('\n') || text.contains('\r')) {
      _submitScannerText(text);
      return;
    }
    try {
      SetupQr.parse(text.trim());
      _submitScannerText(text);
      return;
    } on FormatException {
      // A keyboard-wedge scanner may send QR characters without an Enter suffix.
      // Wait briefly for the rest of an incomplete or unrelated scan.
    }
    _scannerIdleTimer?.cancel();
    _scannerIdleTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted && !_busy) _submitScannerText(_scannerText.text);
    });
  }

  void _submitScannerText(String text) {
    if (_busy) return;
    _scannerIdleTimer?.cancel();
    _scannerText.clear();
    final raw = text.trim();
    if (raw.isNotEmpty) _apply(raw);
  }

  void _armDeviceScanner() {
    if (_busy) return;
    _scannerFocus.requestFocus();
    setState(() {
      _verified = false;
      _failed = false;
      _message =
          'Point the device scanner at the setup QR code. No Enter key is needed.';
    });
  }

  Future<void> _saveConfiguration(Uri url) async {
    final urlBox = Hive.box(HiveBoxes.urlBox);
    final authBox = Hive.box(HiveBoxes.authenticationBox);
    await urlBox.put(HiveBoxes.urlBoxKey, url.toString());
    await authBox.put(HiveBoxes.isConfiguredKey, true);
    await urlBox.flush();
    await authBox.flush();
  }

  @override
  void dispose() {
    _scannerIdleTimer?.cancel();
    _scannerText.dispose();
    _scannerFocus.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    if (_busy) return;
    String? scanned;
    try {
      scanned = await Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => const SetupQrCameraScreen(),
      ));
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _message = 'Could not open the QR scanner.';
        });
        _scannerFocus.requestFocus();
      }
      return;
    }
    if (!mounted || scanned == null || scanned.isEmpty) {
      if (mounted) _scannerFocus.requestFocus();
      return;
    }
    await _apply(scanned);
  }

  Future<void> _openKioskSettings() async {
    try {
      await _kioskChannel.invokeMethod<void>('showAdmin');
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
            () => _message = error.message ?? 'Could not open kiosk settings.');
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() =>
            _message = 'Kiosk settings are available in the Android app.');
      }
    }
  }

  Future<void> _apply(String raw) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _verified = false;
      _failed = false;
      _message = 'Reading setup QR…';
    });
    try {
      final qr = SetupQr.parse(raw);
      final checkShop = widget.checkShop ??
          context.read<UserValidationViewModel>().checkShopBaseUri;
      final managedDevice = qr.kioskPassword != null &&
          await _kioskChannel.invokeMethod<bool>('isDeviceOwner') == true;
      if (managedDevice) {
        final ready = await _kioskChannel.invokeMethod<bool>(
            'canEnableFromQr', {'kioskPassword': qr.kioskPassword});
        if (ready != true) {
          throw const SetupQrException(
              'The QR maintenance password does not match this managed device.');
        }
      }
      setState(() => _message = 'Verifying shop URL: ${qr.shopUrl}');
      final flow = SetupQrFlow(
        checkShop: checkShop,
        saveConfiguration: widget.saveConfiguration ?? _saveConfiguration,
      );
      await flow.run(qr);
      if (managedDevice) {
        if (mounted) setState(() => _message = 'Starting managed kiosk…');
        final locked = await _kioskChannel.invokeMethod<bool>('enableFromQr', {
          'shopUrl': qr.shopUrl.toString(),
          'kioskPassword': qr.kioskPassword,
        });
        if (locked != true) {
          throw const SetupQrException(
              'Android did not enter managed kiosk mode. Check StageNow enrollment.');
        }
      }
      if (!mounted) return;
      setState(() {
        _verified = true;
        final kioskMessage = managedDevice
            ? 'Managed kiosk enabled. Opening price checker…'
            : qr.kioskPassword != null
                ? 'Shop configured. For screen pinning, open Kiosk settings and confirm the Android prompt.'
                : 'Opening price checker…';
        _message = 'Verified: ${qr.shopUrl}\n'
            'Setup code ${qr.setupCode} configured. '
            '$kioskMessage';
      });
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
          context, Routes.priceCheckerScreen, (route) => false);
    } on FormatException catch (error) {
      if (mounted) {
        setState(() {
          _failed = true;
          _message = error.message;
        });
      }
    } on SetupQrException catch (error) {
      if (mounted) {
        setState(() {
          _failed = true;
          _message = error.message;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _failed = true;
          _message = error.message ?? 'Managed kiosk setup failed.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _message =
              'Setup could not finish. Check the network and try scanning again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _scannerFocus.requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 1,
            height: 1,
            child: Opacity(
              opacity: 0,
              child: TextField(
                key: const ValueKey('setup-qr-scanner-input'),
                controller: _scannerText,
                focusNode: _scannerFocus,
                autofocus: true,
                keyboardType: TextInputType.none,
                maxLines: null,
                enableSuggestions: false,
                autocorrect: false,
                onChanged: _scannerChanged,
                onSubmitted: _submitScannerText,
                decoration: const InputDecoration(border: InputBorder.none),
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('scan-setup-qr-camera'),
                onPressed: _busy ? null : _scan,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Scan QR with camera'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('scan-setup-qr-device'),
                onPressed: _busy ? null : _armDeviceScanner,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan QR with device scanner'),
              ),
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                OutlinedButton.icon(
                  key: const ValueKey('open-kiosk-settings'),
                  onPressed: _busy ? null : _openKioskSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Kiosk settings'),
                ),
            ],
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _verified
                      ? const Color(0xFFE5F4E8)
                      : _failed
                          ? const Color(0xFFFFEBE9)
                          : Colors.white.withValues(alpha: .9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    _verified
                        ? Icons.verified_rounded
                        : _failed
                            ? Icons.error_outline
                            : Icons.info_outline,
                    color: _verified
                        ? Colors.green.shade800
                        : _failed
                            ? Colors.red.shade800
                            : Colors.black87,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                      child: Text(_message!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.black87))),
                ]),
              ),
            ),
        ]),
      );
}
