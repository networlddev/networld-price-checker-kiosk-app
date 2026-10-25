class StockDetails {
  String? shelfNo;
  String? rackNo;
  dynamic contain;
  dynamic stock;

  /// Stock can be missing before a scan, or returned as text by the shop API.
  bool get hasPositiveStock {
    final value = stock is num ? stock as num : num.tryParse('$stock');
    return value != null && value.isFinite && value > 0;
  }

  String get stockDisplay => hasPositiveStock ? stock.toString() : 'Null';

  StockDetails({this.shelfNo, this.rackNo, this.contain, this.stock});

  StockDetails.fromJson(Map<String, dynamic> json) {
    shelfNo = json['ShelfNo'];
    rackNo = json['RackNo'];
    contain = json['Contain'];
    stock = json['Stock'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['ShelfNo'] = shelfNo;
    data['RackNo'] = rackNo;
    data['Contain'] = contain;
    data['Stock'] = stock;
    return data;
  }
}
