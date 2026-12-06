import 'package:flutter/material.dart';
import 'package:netpospricechecker/core/utils/setup_qr.dart';
import 'kiosk_admin_access.dart';

/// Draw a focusable startup screen before opening device storage.
class PriceCheckerStartup extends StatefulWidget {
  const PriceCheckerStartup(
      {super.key, required this.initialize, required this.child});
  final Future<void> Function() initialize;
  final Widget child;
  @override
  State<PriceCheckerStartup> createState() => _PriceCheckerStartupState();
}

class _PriceCheckerStartupState extends State<PriceCheckerStartup> {
  bool _ready = false, _failed = false, _loading = false;
  String? _failureMessage;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    if (!mounted || _loading) return;
    setState(() {
      _failed = false;
      _loading = true;
      _failureMessage = null;
    });
    try {
      await widget.initialize();
      if (mounted) {
        setState(() {
          _ready = true;
          _loading = false;
        });
      }
    } catch (error, stack) {
      debugPrint(
          'Networld startup storage initialization failed: $error\n$stack');
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
          _failureMessage = error is SetupQrException ? error.message : null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.child;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) =>
          KioskAdminAccess(child: child ?? const SizedBox.shrink()),
      home: Scaffold(
          backgroundColor: const Color(0xFFF9F7F4),
          body: Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Networld Price Checker',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Color(0xFF74253E),
                            fontSize: 24,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 24),
                    if (!_failed)
                      const CircularProgressIndicator(color: Color(0xFF74253E)),
                    const SizedBox(height: 16),
                    Text(
                        _failed
                            ? (_failureMessage ??
                                'Saved settings could not be opened. Retry or contact Networld support.')
                            : 'Starting price checker…',
                        textAlign: TextAlign.center),
                    if (_failed)
                      TextButton(
                          onPressed: _initialize, child: const Text('Retry')),
                  ])))),
    );
  }
}
