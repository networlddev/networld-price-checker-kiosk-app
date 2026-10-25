import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:netpospricechecker/core/utils/company_logo_controller.dart';
import 'package:netpospricechecker/app_constants/images_paths.dart';
import 'package:netpospricechecker/view/widgets/custom_dialogue_box.dart';
import 'package:netpospricechecker/view/widgets/price_checker_dashboard.dart';
import 'package:netpospricechecker/view/widgets/scan_visual.dart';
import 'package:netpospricechecker/view/widgets/stock_information_dialog.dart';
import 'package:netpospricechecker/view_models/price_checker_view_model.dart';
import 'package:provider/provider.dart';

class PriceCheckerScreen extends StatefulWidget {
  const PriceCheckerScreen({super.key});
  @override
  State<PriceCheckerScreen> createState() => _PriceCheckerScreenState();
}

class _PriceCheckerScreenState extends State<PriceCheckerScreen>
    with WidgetsBindingObserver {
  final _barcodeController = TextEditingController();
  final _barcodeFocus = FocusNode(debugLabel: 'Barcode scanner');
  final _reconfigureController = TextEditingController();
  final _reconfigureForm = GlobalKey<FormState>();
  late PriceCheckerViewModel _model;
  late CompanyLogoController _logo;
  Timer? _logoTimer;
  bool _dialogOpen = false;
  bool _checking = false;
  String? _queuedBarcode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _model = context.read<PriceCheckerViewModel>();
    _model.addListener(_onModelChanged);
    _logo = CompanyLogoController(
        resolveSource: _model.fetchCompanyImageStatus,
        readCache: _model.readCachedCompanyLogo,
        saveCache: _model.saveCachedCompanyLogo);
    unawaited(_logo.initialize());
    _startLogoChecks();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _model.handleAdsImage(false);
      _model.fetchImages();
      _focusScanner();
    });
  }

  void _startLogoChecks() {
    _logoTimer?.cancel();
    _logoTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      unawaited(_logo.refresh());
    });
  }

  void _focusScanner() {
    if (!mounted || _dialogOpen) return;
    _barcodeFocus.requestFocus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_logo.refresh());
      _startLogoChecks();
      if (!_checking && !_dialogOpen) _model.resumeIdleCycle();
      _focusScanner();
    } else {
      _logoTimer?.cancel();
      _model.pauseIdleCycle();
    }
  }

  void _onModelChanged() {
    if (!_model.showReconfigureDialog || _dialogOpen || !mounted) return;
    _dialogOpen = true;
    _model.pauseIdleCycle();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await showTextFieldDialogue(
            context,
            _reconfigureForm,
            _reconfigureController,
            'Server not responding. Enter the support password to reconfigure the price checker.',
            title: 'Reconfigure',
            hintText: 'Password',
            positiveButtonText: 'Re-config',
            negativeButtonText: 'Cancel');
      } finally {
        _model.showReconfigureDialog = false;
        _dialogOpen = false;
        _model.resumeIdleCycle();
        _reconfigureController.clear();
        _focusScanner();
      }
    });
  }

  void _barcodeChanged(String value) {
    if (!value.contains('\n') && !value.contains('\r')) return;
    _barcodeController.clear();
    for (final code
        in value.split(RegExp(r'[\r\n]+')).where((s) => s.trim().isNotEmpty)) {
      _lookup(code.trim());
    }
  }

  Future<void> _lookup(String code) async {
    if (code.isEmpty || _dialogOpen) return;
    _barcodeController.clear();
    if (_checking) {
      _queuedBarcode = code;
      return;
    }
    _model.pauseIdleCycle();
    _model.handleBarcodeScan();
    setState(() => _checking = true);
    try {
      await _model.checkPrice(code);
    } catch (_) {
      _model.clearScannedValue();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Unable to check this item. Please try scanning again.')));
      }
    } finally {
      if (mounted) {
        setState(() => _checking = false);
        _model.resumeIdleCycle();
        final next = _queuedBarcode;
        _queuedBarcode = null;
        if (next != null) {
          _lookup(next);
        } else {
          _focusScanner();
        }
      }
    }
  }

  Future<void> _showStock() async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    _model.pauseIdleCycle();
    try {
      await showDialog<void>(
          context: context,
          builder: (_) => StockInformationDialog(stock: _model.stockDetails));
    } finally {
      _dialogOpen = false;
      _model.resumeIdleCycle();
      _focusScanner();
    }
  }

  Future<void> _refresh() async {
    await _logo.refresh();
    await _model.refreshData();
    _focusScanner();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _logoTimer?.cancel();
    _logo.dispose();
    _model.removeListener(_onModelChanged);
    _model.pauseIdleCycle();
    _barcodeController.dispose();
    _barcodeFocus.dispose();
    _reconfigureController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<PriceCheckerViewModel>();
    return Scaffold(
        backgroundColor: checkerCanvas,
        body: Stack(children: [
          Listener(
            onPointerDown: (_) {
              _model.recordActivity();
              if (!_dialogOpen) _focusScanner();
            },
            child: RefreshIndicator(
              onRefresh: _refresh,
              color: checkerWine,
              child: PriceCheckerDashboard(
                logo: AnimatedBuilder(
                    animation: _logo,
                    builder: (context, _) {
                      final logo = _logo.current;
                      Widget fallback(BuildContext context, Object error,
                              StackTrace? trace) =>
                          Image.asset(ImagesPath.networldHomePageLogo,
                              fit: BoxFit.contain);
                      return logo.bytes != null
                          ? Image.memory(logo.bytes!,
                              fit: BoxFit.contain,
                              cacheWidth: 512,
                              gaplessPlayback: true,
                              errorBuilder: fallback)
                          : Image.asset(logo.source,
                              fit: BoxFit.contain, errorBuilder: fallback);
                    }),
                onShowStock: _showStock,
                onRefresh: _refresh,
                hasProduct:
                    model.productDetails != null && model.barcode.isNotEmpty,
                productName: model.productName,
                description: model.description,
                barcode: model.barcode,
                price: model.price,
                isLoading: (_checking && model.productDetails == null) ||
                    model.isLoading,
              ),
            ),
          ),
          if (model.showImages &&
              !_checking &&
              !_dialogOpen &&
              model.advertisements.isNotEmpty)
            Positioned.fill(
              child: Listener(
                onPointerDown: (_) {
                  _model.recordActivity();
                  _focusScanner();
                },
                child: ColoredBox(
                  key: const ValueKey('fullscreen-advertisement'),
                  color: Colors.black,
                  child: Image.network(
                    model
                        .advertisements[model.advertisementIndex %
                            model.advertisements.length]
                        .imageUri!,
                    fit: BoxFit.fill,
                    errorBuilder: (_, error, trace) => const ColoredBox(
                        color: checkerCanvas, child: ScanVisual()),
                  ),
                ),
              ),
            ),
          // The existing scanner wedge writes into this focused field; no on-screen keyboard is needed.
          Positioned(
              key: const ValueKey('persistent-scanner-input'),
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: Opacity(
                opacity: 0,
                child: TextField(
                    key: const ValueKey('barcode-input'),
                    controller: _barcodeController,
                    focusNode: _barcodeFocus,
                    autofocus: true,
                    keyboardType: TextInputType.none,
                    maxLines: null,
                    enableSuggestions: false,
                    autocorrect: false,
                    onChanged: _barcodeChanged,
                    onSubmitted: (value) => _lookup(value.trim()),
                    decoration: const InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero)),
              )),
        ]));
  }
}
