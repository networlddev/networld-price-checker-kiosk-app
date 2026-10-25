import 'dart:async';
import 'package:netpospricechecker/core/utils/scan_diagnostics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:netpospricechecker/app_constants/hive_boxes.dart';
import 'package:netpospricechecker/core/utils/shop_connection_details.dart';

/// An invisible service area available even on setup and error screens.
class KioskAdminAccess extends StatefulWidget {
  final Widget child;
  const KioskAdminAccess({super.key, required this.child});

  @override
  State<KioskAdminAccess> createState() => _KioskAdminAccessState();
}

class _KioskAdminAccessState extends State<KioskAdminAccess> {
  static const _channel = MethodChannel('networld/kiosk');
  Timer? _window;
  int _taps = 0;
  bool _opening = false;

  Future<void> _tap() async {
    if (_opening) return;
    _window ??= Timer(const Duration(seconds: 3), () {
      _taps = 0;
      _window = null;
    });
    if (++_taps < 5) return;
    _taps = 0;
    _window?.cancel();
    _window = null;
    _opening = true;
    try {
      Map<String, String> connection = const {};
      if (Hive.isBoxOpen(HiveBoxes.urlBox)) {
        connection = shopConnectionDetails(
            Hive.box(HiveBoxes.urlBox).get(HiveBoxes.urlBoxKey));
      }
      await _channel.invokeMethod<void>(
          'showAdmin', {...connection, ...ScanDiagnostics.details});
    } on PlatformException {
      // Device enrollment and policy errors are presented by Android.
    } on MissingPluginException {
      // Kiosk management is only available in the Android build.
    } finally {
      _opening = false;
    }
  }

  @override
  void dispose() {
    _window?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return widget.child;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          right: 0,
          bottom: 0,
          width: 112,
          height: 112,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _tap,
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}
