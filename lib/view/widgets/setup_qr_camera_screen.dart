import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Camera-only QR capture. The scanner stays in Flutter's navigation stack,
/// so a canceled scan cannot deliver a stale Android activity result.
class SetupQrCameraScreen extends StatefulWidget {
  const SetupQrCameraScreen({super.key});

  @override
  State<SetupQrCameraScreen> createState() => _SetupQrCameraScreenState();
}

class _SetupQrCameraScreenState extends State<SetupQrCameraScreen> {
  MobileScannerController? _controller;
  late final Future<CameraFacing?> _facing;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _facing = _preferredFacing();
  }

  Future<CameraFacing?> _preferredFacing() async {
    try {
      const channel = MethodChannel('networld/kiosk');
      final facing =
          await channel.invokeMethod<String>('preferredCameraFacing');
      if (facing == 'none') return null;
      return facing == 'front' ? CameraFacing.front : CameraFacing.back;
    } on MissingPluginException {
      return CameraFacing.back;
    } catch (_) {
      return CameraFacing.back;
    }
  }

  void _detected(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final text = barcode.rawValue;
      if (text == null || text.isEmpty) continue;
      _handled = true;
      Navigator.of(context).pop(text);
      return;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: const Text('Scan setup QR')),
        body: FutureBuilder<CameraFacing?>(
          future: _facing,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final facing = snapshot.data;
            if (facing == null) {
              return const Center(
                child: Text(
                    'This device has no camera. Use the device scanner.',
                    style: TextStyle(color: Colors.white)),
              );
            }
            final controller = _controller ??= MobileScannerController(
              facing: facing,
              formats: const [BarcodeFormat.qrCode],
              detectionSpeed: DetectionSpeed.noDuplicates,
            );
            return Stack(children: [
              MobileScanner(
                controller: controller,
                onDetect: _detected,
                errorBuilder: (context, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Camera could not start: ${error.errorCode.name}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Point the camera at the setup QR code',
                      style: TextStyle(color: Colors.white, fontSize: 18)),
                ),
              ),
            ]);
          },
        ),
      );
}
