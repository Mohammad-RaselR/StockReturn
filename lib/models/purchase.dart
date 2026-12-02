class PurchaseItem {
  final int? id;
  final int? purchaseId;
  final int productId;
  final String? productNameEn;
  final String? productNameBn;
  final double quantity;
  final String unit;
  final int unitPricePoisha;
  final int discountPoisha;
  final double vatPercent;
  final int vatAmountPoisha;
  final int lineTotalPoisha;
  final double returnedQty;

  const PurchaseItem({
    this.id,
    this.purchaseId,
    required this.productId,
    this.productNameEn,
    this.productNameBn,
    required this.quantity,
    required this.unit,
    required this.unitPricePoisha,
    this.discountPoisha = 0,
    this.vatPercent = 0,
    this.vatAmountPoisha = 0,
    required this.lineTotalPoisha,
    this.returnedQty = 0,
  });

  double get eligibleReturnQty =>
      (quantity - returnedQty).clamp(0, double.infinity);

  String productDisplayName({bool isBangla = false}) {
    if (isBangla && productNameBn != null && productNameBn!.trim().isNotEmpty) {
      return productNameBn!;
    }
    return productNameEn ?? 'Product #$productId';
  }

  static int computeLineTotal({
    required double quantity,
    required int unitPricePoisha,
    int discountPoisha = 0,
    double vatPercent = 0,
    int vatAmountPoisha = 0,
  }) {
    final gross = (quantity * unitPricePoisha).round();
    final net = (gross - discountPoisha).clamp(0, gross);
    final vat = vatAmountPoisha > 0
        ? vatAmountPoisha
        : (vatPercent > 0 ? (net * vatPercent / 100.0).round() : 0);
    return net + vat;
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    if (purchaseId != null) 'purchase_id': purchaseId,
    'product_id': productId,
    'quantity': quantity,
    'unit': unit,
    'unit_price_poisha': unitPricePoisha,
    'discount_poisha': discountPoisha,
    'vat_percent': vatPercent,
    'vat_amount_poisha': vatAmountPoisha,
    'line_total_poisha': lineTotalPoisha,
  };

  factory PurchaseItem.fromMap(Map<String, dynamic> map) => PurchaseItem(
    id: map['id'] as int?,
    purchaseId: map['purchase_id'] as int?,
    productId: map['product_id'] as int,
    productNameEn: map['product_name_en'] as String?,
    productNameBn: map['product_name_bn'] as String?,
    quantity: (map['quantity'] as num).toDouble(),
    unit: map['unit'] as String,
    unitPricePoisha: map['unit_price_poisha'] as int,
    discountPoisha: map['discount_poisha'] as int? ?? 0,
    vatPercent: (map['vat_percent'] as num?)?.toDouble() ?? 0,
    vatAmountPoisha: map['vat_amount_poisha'] as int? ?? 0,
    lineTotalPoisha: map['line_total_poisha'] as int,
    returnedQty: (map['returned_qty'] as num?)?.toDouble() ?? 0,
  );
}

class PurchasePayment {
  final int? id;
  final int supplierId;
  final int? purchaseId;
  final String paymentDate;
  final int amountPoisha;
  final String paymentMethod;
  final String? referenceNumber;
  final String? notes;
  final String createdAt;

  const PurchasePayment({
    this.id,
    required this.supplierId,
    this.purchaseId,
    required this.paymentDate,
    required this.amountPoisha,
    required this.paymentMethod,
    this.referenceNumber,
    this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'supplier_id': supplierId,
    'purchase_id': purchaseId,
    'payment_date': paymentDate,
    'amount_poisha': amountPoisha,
    'payment_method': paymentMethod,
    'reference_number': referenceNumber,
    'notes': notes,
    'created_at': createdAt,
  };

  factory PurchasePayment.fromMap(Map<String, dynamic> map) => PurchasePayment(
    id: map['id'] as int?,
    supplierId: map['supplier_id'] as int,
    purchaseId: map['purchase_id'] as int?,
    paymentDate: map['payment_date'] as String,
    amountPoisha: map['amount_poisha'] as int,
    paymentMethod: map['payment_method'] as String,
    referenceNumber: map['reference_number'] as String?,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
  );
}

class Purchase {
  final int? id;
  final String purchaseCode;
  final int supplierId;
  final String? supplierName;
  final String purchaseDate;
  final String? invoiceNumber;
  final String? mushakReference;
  final String purchaseType;
  final String paymentMethod;
  final int subtotalPoisha;
  final int discountPoisha;
  final double vatPercent;
  final int vatAmountPoisha;
  final int totalAmountPoisha;
  final int paidAmountPoisha;
  final int creditAdjustedPoisha;
  final String? notes;
  final String createdAt;
  final String updatedAt;
  final List<PurchaseItem> items;
  final List<PurchasePayment> payments;

  const Purchase({
    this.id,
    required this.purchaseCode,
    required this.supplierId,
    this.supplierName,
    required this.purchaseDate,
    this.invoiceNumber,
    this.mushakReference,
    required this.purchaseType,
    required this.paymentMethod,
    required this.subtotalPoisha,
    this.discountPoisha = 0,
    this.vatPercent = 0,
    this.vatAmountPoisha = 0,
    required this.totalAmountPoisha,
    this.paidAmountPoisha = 0,
    this.creditAdjustedPoisha = 0,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.items = const [],
    this.payments = const [],
  });

  int get outstandingPoisha =>
      (totalAmountPoisha - paidAmountPoisha - creditAdjustedPoisha).clamp(
        0,
        totalAmountPoisha,
      );

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'purchase_code': purchaseCode,
    'supplier_id': supplierId,
    'purchase_date': purchaseDate,
    'invoice_number': invoiceNumber,
    'mushak_reference': mushakReference,
    'purchase_type': purchaseType,
    'payment_method': paymentMethod,
    'subtotal_poisha': subtotalPoisha,
    'discount_poisha': discountPoisha,
    'vat_percent': vatPercent,
    'vat_amount_poisha': vatAmountPoisha,
    'total_amount_poisha': totalAmountPoisha,
    'notes': notes,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory Purchase.fromMap(
    Map<String, dynamic> map, {
    List<PurchaseItem> items = const [],
    List<PurchasePayment> payments = const [],
  }) => Purchase(
    id: map['id'] as int?,
    purchaseCode: map['purchase_code'] as String,
    supplierId: map['supplier_id'] as int,
    supplierName: map['supplier_name'] as String?,
    purchaseDate: map['purchase_date'] as String,
    invoiceNumber: map['invoice_number'] as String?,
    mushakReference: map['mushak_reference'] as String?,
    purchaseType: map['purchase_type'] as String,
    paymentMethod: map['payment_method'] as String,
    subtotalPoisha: map['subtotal_poisha'] as int? ?? 0,
    discountPoisha: map['discount_poisha'] as int? ?? 0,
    vatPercent: (map['vat_percent'] as num?)?.toDouble() ?? 0,
    vatAmountPoisha: map['vat_amount_poisha'] as int? ?? 0,
    totalAmountPoisha: map['total_amount_poisha'] as int? ?? 0,
    paidAmountPoisha: map['paid_amount_poisha'] as int? ?? 0,
    creditAdjustedPoisha: map['credit_adjusted_poisha'] as int? ?? 0,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
    updatedAt: map['updated_at'] as String,
    items: items,
    payments: payments,
  );
}
