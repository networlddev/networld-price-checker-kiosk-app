import 'dart:math' as math;
import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'scan_visual.dart';

/// Presentation only: scanning, ERP requests and configuration stay in the screen/view model.
class PriceCheckerDashboard extends StatelessWidget {
  const PriceCheckerDashboard(
      {super.key,
      required this.logo,
      required this.onShowStock,
      this.onRefresh,
      this.productName = '',
      this.description = '',
      this.barcode = '',
      this.price = '',
      this.hasProduct = false,
      this.isLoading = false,
      this.idleVisual});
  final Widget logo;
  final VoidCallback onShowStock;
  final VoidCallback? onRefresh;
  final String productName, description, barcode, price;
  final bool hasProduct, isLoading;
  final Widget? idleVisual;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: checkerCanvas,
        child: SafeArea(child: LayoutBuilder(builder: (context, viewport) {
          final wide = viewport.maxWidth >= 740 ||
              (viewport.maxWidth >= 560 &&
                  viewport.maxWidth > viewport.maxHeight);
          final compactPortrait =
              !wide && (viewport.maxWidth < 500 || viewport.maxHeight < 760);
          final compact = viewport.maxHeight < 650;
          final edge = (viewport.maxWidth * .0535).clamp(22.0, 90.0);
          return Column(children: [
            Container(
                height: 5,
                decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [
                  checkerWine,
                  Color(0xFFB95E72),
                  checkerGold
                ]))),
            Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1680),
                    child: Container(
                      height: compact ? 72 : (wide ? 100 : 80),
                      margin: EdgeInsets.symmetric(horizontal: edge),
                      decoration: const BoxDecoration(
                          border:
                              Border(bottom: BorderSide(color: checkerLine))),
                      child: Row(children: [
                        Expanded(
                            child: GestureDetector(
                                key: const ValueKey('company-logo'),
                                onDoubleTap: onShowStock,
                                onLongPress: onRefresh,
                                child: Semantics(
                                    label:
                                        'Company logo. Double tap for item information.',
                                    button: true,
                                    child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                  width: wide ? 164 : 125,
                                                  height: compact ? 47 : 62,
                                                  child: logo),
                                              if (wide) ...[
                                                Container(
                                                    height: 32,
                                                    width: 1,
                                                    color: checkerLine,
                                                    margin: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 18)),
                                                const Text('PRICE\nCHECKER',
                                                    style: TextStyle(
                                                        color: checkerWine,
                                                        fontSize: 11,
                                                        height: 1.6,
                                                        letterSpacing: 2.1,
                                                        fontWeight:
                                                            FontWeight.w800)),
                                              ],
                                            ]))))),
                        if (viewport.maxWidth > 1100) ...[
                          const Text('SMART SHOPPING, MADE SIMPLE',
                              style: TextStyle(
                                  color: Color(0xFF8A8285),
                                  fontSize: 11,
                                  letterSpacing: 1.6,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(width: 22),
                        ],
                        Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: wide ? 15 : 11, vertical: 10),
                            decoration: BoxDecoration(
                                color: const Color(0xFFECF6EE),
                                border:
                                    Border.all(color: const Color(0xFFD6E6D8)),
                                borderRadius: BorderRadius.circular(50)),
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                      color: Color(0xFF3C9C68),
                                      shape: BoxShape.circle)),
                              const SizedBox(width: 8),
                              Text(isLoading ? 'Checking…' : 'Ready to scan',
                                  style: TextStyle(
                                      color: const Color(0xFF355D48),
                                      fontSize: wide ? 13 : 11,
                                      fontWeight: FontWeight.w700)),
                            ])),
                      ]),
                    ))),
            Expanded(
                child: Center(
                    child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1680),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    edge, compact ? 12 : 22, edge, compact ? 12 : 26),
                child: LayoutBuilder(builder: (context, main) {
                  final content = hasProduct
                      ? _ProductCopy(
                          productName: productName,
                          description: description,
                          barcode: barcode,
                          onShowStock: onShowStock)
                      : _IdleCopy(
                          compact: compactPortrait ||
                              (wide && viewport.maxHeight < 450),
                          titleSize: (viewport.maxWidth * .056)
                              .clamp(wide ? 48.0 : 52.0, wide ? 98.0 : 70.0));
                  final visual = isLoading
                      ? const _LoadingVisual()
                      : hasProduct
                          ? GestureDetector(
                              key: const ValueKey('price-stock-access'),
                              onDoubleTap: onShowStock,
                              child: _PriceVisual(
                                  price: price,
                                  productName: productName,
                                  offer: description))
                          : idleVisual ?? const ScanVisual();
                  if (wide) {
                    final gap = (viewport.maxWidth * .04).clamp(24.0, 70.0);
                    return Row(children: [
                      Expanded(
                          flex: 47,
                          child: LayoutBuilder(
                              builder: (context, left) => Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: SizedBox(
                                          width: left.maxWidth,
                                          child: content))))),
                      SizedBox(width: gap),
                      Expanded(
                          flex: 53,
                          child: Center(
                              child: SizedBox(
                                  height: math.min(main.maxHeight, 740),
                                  child: visual))),
                    ]);
                  }
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasProduct || isLoading) ...[
                          Expanded(flex: 52, child: visual),
                          const SizedBox(height: 18),
                          Expanded(
                              flex: 48,
                              child: SingleChildScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  child: content)),
                        ] else ...[
                          Expanded(
                              flex: compactPortrait ? 50 : 47,
                              child: LayoutBuilder(
                                  builder: (context, copy) => Align(
                                      alignment: Alignment.centerLeft,
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: SizedBox(
                                              width: copy.maxWidth,
                                              child: content))))),
                          const SizedBox(height: 16),
                          Expanded(
                              flex: compactPortrait ? 50 : 53, child: visual),
                        ],
                      ]);
                }),
              ),
            ))),
            Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1680),
                    child: Container(
                      margin: EdgeInsets.symmetric(horizontal: edge),
                      padding:
                          EdgeInsets.symmetric(vertical: compact ? 10 : 16),
                      decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: checkerLine))),
                      child: LayoutBuilder(builder: (context, footer) {
                        const made = Text('Powered by Networld Technologies',
                            style: TextStyle(
                                color: checkerWine,
                                fontSize: 11,
                                fontWeight: FontWeight.w700));
                        const caption = Text('Check the price before you shop.',
                            style: TextStyle(
                                color: Color(0xFF9A9092), fontSize: 11));
                        return footer.maxWidth <
                                470 * MediaQuery.textScalerOf(context).scale(1)
                            ? const Column(
                                children: [caption, SizedBox(height: 5), made])
                            : const Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 24,
                                runSpacing: 5,
                                children: [caption, made]);
                      }),
                    ))),
          ]);
        })),
      );
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 26, height: 2, color: checkerGold),
        const SizedBox(width: 11),
        Flexible(
            child: Text(label,
                style: const TextStyle(
                    color: checkerWine,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.7))),
      ]);
}

class _IdleCopy extends StatelessWidget {
  const _IdleCopy({required this.titleSize, this.compact = false});
  final double titleSize;
  final bool compact;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _Eyebrow('INSTANT PRICE INFORMATION'),
        SizedBox(height: compact ? 10 : 24),
        Text('امسح الباركود لمعرفة السعر',
            textDirection: TextDirection.rtl,
            style: TextStyle(
                color: checkerWine,
                fontSize: compact ? 22 : 28,
                height: 1.4,
                fontWeight: FontWeight.w600)),
        SizedBox(height: compact ? 10 : 16),
        Text.rich(
            const TextSpan(children: [
              TextSpan(text: 'Scan your\n'),
              TextSpan(text: 'barcode.', style: TextStyle(color: checkerWine))
            ]),
            style: TextStyle(
                color: checkerInk,
                fontSize: compact ? 42 : titleSize,
                height: 1.02,
                letterSpacing: -titleSize * .055,
                fontWeight: FontWeight.w800)),
        if (!compact) ...[
          const SizedBox(height: 22),
          const Text(
              "Hold your product’s barcode in front of the scanner to check the price instantly.",
              style: TextStyle(
                  color: Color(0xFF69616A), fontSize: 18, height: 1.55))
        ],
        SizedBox(height: compact ? 14 : 28),
        Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFEAE1DD)),
                borderRadius: BorderRadius.circular(17),
                boxShadow: [
                  BoxShadow(
                      color: checkerWine.withValues(alpha: .035),
                      blurRadius: 25,
                      offset: const Offset(0, 12))
                ]),
            child: Row(children: [
              Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: const Color(0xFFF7E9EC),
                      borderRadius: BorderRadius.circular(11)),
                  child: const Icon(Icons.qr_code_scanner_rounded,
                      color: checkerWine, size: 24)),
              const SizedBox(width: 14),
              const Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Point the barcode towards the scanner',
                        style: TextStyle(
                            color: Color(0xFF3C3138),
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                    SizedBox(height: 5),
                    Text('وجّه الباركود نحو جهاز المسح',
                        textDirection: TextDirection.rtl,
                        style:
                            TextStyle(color: Color(0xFF857982), fontSize: 12)),
                  ])),
            ])),
        if (!compact) ...[
          const SizedBox(height: 30),
          const Wrap(spacing: 18, runSpacing: 12, children: [
            _Step('01', 'Find barcode'),
            _Step('02', 'Hold to scan'),
            _Step('03', 'See price'),
          ])
        ],
      ]);
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.label);
  final String number, label;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFDDD2D2)),
                borderRadius: BorderRadius.circular(7)),
            child: Text(number,
                style: const TextStyle(
                    color: checkerWine,
                    fontSize: 10,
                    fontWeight: FontWeight.w800))),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(color: Color(0xFF797078), fontSize: 11)),
      ]);
}

class _ProductCopy extends StatelessWidget {
  const _ProductCopy(
      {required this.productName,
      required this.description,
      required this.barcode,
      required this.onShowStock});
  final String productName, description, barcode;
  final VoidCallback onShowStock;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _Eyebrow('YOUR PRODUCT'),
        const SizedBox(height: 22),
        const Text('تفاصيل المنتج',
            textDirection: TextDirection.rtl,
            style: TextStyle(color: checkerWine, fontSize: 25)),
        const SizedBox(height: 16),
        Text(productName.isEmpty ? 'Product details' : productName,
            style: const TextStyle(
                color: checkerInk,
                fontSize: 38,
                height: 1.15,
                letterSpacing: -1,
                fontWeight: FontWeight.w800)),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(description,
              style: const TextStyle(
                  color: checkerMuted, fontSize: 18, height: 1.45))
        ],
        const SizedBox(height: 24),
        ProductBarcode(data: barcode),
        const SizedBox(height: 24),
        OutlinedButton.icon(
            onPressed: onShowStock,
            icon: const Icon(Icons.inventory_2_outlined, size: 19),
            label: const Text('Item information'),
            style: OutlinedButton.styleFrom(
                foregroundColor: checkerWine,
                side: const BorderSide(color: Color(0xFFDDC5CC)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)))),
        const SizedBox(height: 22),
        const Text('Scan another item to check its price.',
            style: TextStyle(color: checkerMuted, fontSize: 14)),
      ]);
}

class ProductBarcode extends StatelessWidget {
  const ProductBarcode({super.key, required this.data});
  final String data;
  @override
  Widget build(BuildContext context) {
    String? svg;
    try {
      if (data.isNotEmpty) {
        svg = Barcode.code128()
            .toSvg(data, width: 350, height: 70, drawText: false);
      }
    } catch (_) {
      /* Keep the original value visible if its format cannot be drawn. */
    }
    return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: checkerLine),
            borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (svg != null)
            SizedBox(
                height: 60,
                width: 350,
                child: SvgPicture.string(svg, alignment: Alignment.centerLeft)),
          const SizedBox(height: 10),
          Text(data,
              style: const TextStyle(
                  color: checkerMuted, fontSize: 14, letterSpacing: 1.5)),
        ]));
  }
}

class _PriceVisual extends StatelessWidget {
  const _PriceVisual(
      {required this.price, required this.productName, required this.offer});
  final String price, productName, offer;
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        final compact = bounds.maxHeight < 350;
        return Container(
          key: const ValueKey('product-price-card'),
          padding: EdgeInsets.all(compact ? 16 : 28),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: const Color(0xFFEADDD9)),
              gradient: const RadialGradient(
                  center: Alignment(0, -.3),
                  radius: 1.2,
                  colors: [Color(0xFFFFFDFB), Color(0xFFF4EBE5)])),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Flexible(
                flex: 3,
                fit: FlexFit.tight,
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                        width: bounds.maxWidth - (compact ? 32 : 56),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _Eyebrow('YOUR ITEM / المنتج'),
                              SizedBox(height: compact ? 6 : 16),
                              Text(productName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: checkerInk,
                                      fontSize: compact ? 20 : 30,
                                      height: 1.15,
                                      fontWeight: FontWeight.w800)),
                            ])))),
            Expanded(
                flex: 5,
                child: Center(
                    child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: SizedBox(
                            key: ValueKey(price),
                            width: double.infinity,
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(price,
                                    style: const TextStyle(
                                        color: checkerWine,
                                        fontSize: 138,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -6))))))),
            if (offer.trim().isNotEmpty)
              Flexible(
                  flex: 3,
                  fit: FlexFit.tight,
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                          width: bounds.maxWidth - (compact ? 32 : 56),
                          padding: EdgeInsets.all(compact ? 10 : 18),
                          decoration: BoxDecoration(
                              color: const Color(0xFFF2E6D3),
                              border: Border.all(
                                  color: checkerGold.withValues(alpha: .4)),
                              borderRadius: BorderRadius.circular(16)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('SPECIAL OFFER / عرض خاص',
                                    style: TextStyle(
                                        color: checkerWine,
                                        fontSize: 11,
                                        letterSpacing: 1.1,
                                        fontWeight: FontWeight.w800)),
                                const SizedBox(height: 6),
                                Text(offer,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: checkerInk,
                                        fontSize: 17,
                                        height: 1.3,
                                        fontWeight: FontWeight.w600)),
                              ])))),
            if (offer.trim().isEmpty)
              const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Scan complete / تم المسح',
                      style: TextStyle(
                          color: checkerWine,
                          fontSize: 13,
                          fontWeight: FontWeight.w600))),
          ]),
        );
      });
}

class _LoadingVisual extends StatelessWidget {
  const _LoadingVisual();
  @override
  Widget build(BuildContext context) => Container(
      decoration: BoxDecoration(
          color: const Color(0xFFF4EBE5),
          borderRadius: BorderRadius.circular(32)),
      child: const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: checkerWine),
        SizedBox(height: 20),
        Text('Checking your item…',
            style: TextStyle(
                color: checkerWine, fontWeight: FontWeight.w700, fontSize: 18))
      ])));
}
