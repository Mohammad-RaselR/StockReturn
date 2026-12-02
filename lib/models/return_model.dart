class ReturnItem {
  final int? id;
  final int? returnId;
  final int purchaseItemId;
  final int productId;
  final String? productNameEn;
  final String? productNameBn;
  final String? unit;
  final double purchasedQty;
  final double previouslyReturnedQty;
  final double returnQty;
  final int unitPricePoisha;
  final int returnValuePoisha;
  final String? conditionNote;
  final String? notes;

  const ReturnItem({
    this.id,
    this.returnId,
    required this.purchaseItemId,
    required this.productId,
    this.productNameEn,
    this.productNameBn,
    this.unit,
    required this.purchasedQty,
    this.previouslyReturnedQty = 0,
    required this.returnQty,
    required this.unitPricePoisha,
    required this.returnValuePoisha,
    this.conditionNote,
    this.notes,
  });

  double get eligibleQty =>
      (purchasedQty - previouslyReturnedQty).clamp(0, double.infinity);

  String productDisplayName({bool isBangla = false}) {
    if (isBangla && productNameBn != null && productNameBn!.trim().isNotEmpty) {
      return productNameBn!;
    }
    return productNameEn ?? 'Product #$productId';
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    if (returnId != null) 'return_id': returnId,
    'purchase_item_id': purchaseItemId,
    'product_id': productId,
    'purchased_qty': purchasedQty,
    'previously_returned_qty': previouslyReturnedQty,
    'return_qty': returnQty,
    'unit_price_poisha': unitPricePoisha,
    'return_value_poisha': returnValuePoisha,
    'condition_note': conditionNote,
    'notes': notes,
  };

  factory ReturnItem.fromMap(Map<String, dynamic> map) => ReturnItem(
    id: map['id'] as int?,
    returnId: map['return_id'] as int?,
    purchaseItemId: map['purchase_item_id'] as int,
    productId: map['product_id'] as int,
    productNameEn: map['product_name_en'] as String?,
    productNameBn: map['product_name_bn'] as String?,
    unit: map['unit'] as String?,
    purchasedQty: (map['purchased_qty'] as num).toDouble(),
    previouslyReturnedQty:
        (map['previously_returned_qty'] as num?)?.toDouble() ?? 0,
    returnQty: (map['return_qty'] as num).toDouble(),
    unitPricePoisha: map['unit_price_poisha'] as int,
    returnValuePoisha: map['return_value_poisha'] as int,
    conditionNote: map['condition_note'] as String?,
    notes: map['notes'] as String?,
  );
}

class ReturnOrder {
  final int? id;
  final String returnCode;
  final int supplierId;
  final String? supplierName;
  final int purchaseId;
  final String? purchaseCode;
  final String? invoiceReference;
  final String returnDate;
  final String returnReason;
  final String claimType;
  final int totalReturnValuePoisha;
  final double totalReturnQty;
  final String? notes;
  final String createdAt;
  final String updatedAt;
  final int? claimId;
  final String? claimStatus;
  final List<ReturnItem> items;

  const ReturnOrder({
    this.id,
    required this.returnCode,
    required this.supplierId,
    this.supplierName,
    required this.purchaseId,
    this.purchaseCode,
    this.invoiceReference,
    required this.returnDate,
    required this.returnReason,
    required this.claimType,
    required this.totalReturnValuePoisha,
    required this.totalReturnQty,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.claimId,
    this.claimStatus,
    this.items = const [],
  });

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'return_code': returnCode,
    'supplier_id': supplierId,
    'purchase_id': purchaseId,
    'invoice_reference': invoiceReference,
    'return_date': returnDate,
    'return_reason': returnReason,
    'claim_type': claimType,
    'total_return_value_poisha': totalReturnValuePoisha,
    'total_return_qty': totalReturnQty,
    'notes': notes,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory ReturnOrder.fromMap(
    Map<String, dynamic> map, {
    List<ReturnItem> items = const [],
  }) => ReturnOrder(
    id: map['id'] as int?,
    returnCode: map['return_code'] as String,
    supplierId: map['supplier_id'] as int,
    supplierName: map['supplier_name'] as String?,
    purchaseId: map['purchase_id'] as int,
    purchaseCode: map['purchase_code'] as String?,
    invoiceReference: map['invoice_reference'] as String?,
    returnDate: map['return_date'] as String,
    returnReason: map['return_reason'] as String,
    claimType: map['claim_type'] as String,
    totalReturnValuePoisha: map['total_return_value_poisha'] as int? ?? 0,
    totalReturnQty: (map['total_return_qty'] as num?)?.toDouble() ?? 0,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
    updatedAt: map['updated_at'] as String,
    claimId: map['claim_id'] as int?,
    claimStatus: map['claim_status'] as String?,
    items: items,
  );
}
