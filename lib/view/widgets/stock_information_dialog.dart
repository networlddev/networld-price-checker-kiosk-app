import 'package:flutter/material.dart';
import 'package:netpospricechecker/models/stock_details.dart';
import 'scan_visual.dart';

class StockInformationDialog extends StatelessWidget {
  const StockInformationDialog({super.key, required this.stock});
  final StockDetails stock;
  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: checkerCanvas,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Item information',
            style: TextStyle(color: checkerWine, fontWeight: FontWeight.w700)),
        content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              _detail('Stock left', stock.stockDisplay),
              _detail('Rack No.', stock.rackNo),
              _detail('Shelf No.', stock.shelfNo),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK',
                  style: TextStyle(
                      color: checkerWine, fontWeight: FontWeight.w700)))
        ],
      );
  Widget _detail(String label, dynamic value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: Text(label, style: const TextStyle(color: checkerMuted))),
        const SizedBox(width: 20),
        Flexible(
            child: Text(value?.toString() ?? '—',
                textAlign: TextAlign.right,
                style: const TextStyle(
                    color: checkerInk, fontWeight: FontWeight.w700))),
      ]));
}
