class ClaimResolution {
  final int? id;
  final int claimId;
  final String resolutionType; // 'refund', 'replacement', 'credit_adjustment'
  final String resolutionDate;
  final int amountPoisha;
  final double quantity;
  final String? paymentMethod;
  final String? referenceNumber;
  final String? notes;
  final String createdAt;

  const ClaimResolution({
    this.id,
    required this.claimId,
    required this.resolutionType,
    required this.resolutionDate,
    this.amountPoisha = 0,
    this.quantity = 0,
    this.paymentMethod,
    this.referenceNumber,
    this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'claim_id': claimId,
    'resolution_type': resolutionType,
    'resolution_date': resolutionDate,
    'amount_poisha': amountPoisha,
    'quantity': quantity,
    'payment_method': paymentMethod,
    'reference_number': referenceNumber,
    'notes': notes,
    'created_at': createdAt,
  };

  factory ClaimResolution.fromMap(Map<String, dynamic> map) => ClaimResolution(
    id: map['id'] as int?,
    claimId: map['claim_id'] as int,
    resolutionType: map['resolution_type'] as String,
    resolutionDate: map['resolution_date'] as String,
    amountPoisha: map['amount_poisha'] as int? ?? 0,
    quantity: (map['quantity'] as num?)?.toDouble() ?? 0,
    paymentMethod: map['payment_method'] as String?,
    referenceNumber: map['reference_number'] as String?,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
  );
}

class Claim {
  final int? id;
  final String claimCode;
  final int returnId;
  final String? returnCode;
  final String? returnDate;
  final String? returnReason;
  final int supplierId;
  final String? supplierName;
  final String? productSummaryEn;
  final String? productSummaryBn;
  final String claimType;
  final String status;
  final int expectedAmountPoisha;
  final int resolvedAmountPoisha;
  final double expectedQty;
  final double resolvedQty;
  final String? notes;
  final String createdAt;
  final String updatedAt;
  final List<ClaimResolution> resolutions;

  const Claim({
    this.id,
    required this.claimCode,
    required this.returnId,
    this.returnCode,
    this.returnDate,
    this.returnReason,
    required this.supplierId,
    this.supplierName,
    this.productSummaryEn,
    this.productSummaryBn,
    required this.claimType,
    required this.status,
    required this.expectedAmountPoisha,
    this.resolvedAmountPoisha = 0,
    required this.expectedQty,
    this.resolvedQty = 0,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.resolutions = const [],
  });

  int get outstandingAmountPoisha =>
      (expectedAmountPoisha - resolvedAmountPoisha).clamp(
        0,
        expectedAmountPoisha,
      );

  double get outstandingQty =>
      (expectedQty - resolvedQty).clamp(0, expectedQty);

  bool get isClosed =>
      status == 'fully_resolved' ||
      status == 'rejected' ||
      status == 'cancelled';

  String productDisplay({bool isBangla = false}) {
    if (isBangla &&
        productSummaryBn != null &&
        productSummaryBn!.trim().isNotEmpty) {
      return productSummaryBn!;
    }
    return productSummaryEn ?? '';
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'claim_code': claimCode,
    'return_id': returnId,
    'supplier_id': supplierId,
    'claim_type': claimType,
    'status': status,
    'expected_amount_poisha': expectedAmountPoisha,
    'resolved_amount_poisha': resolvedAmountPoisha,
    'expected_qty': expectedQty,
    'resolved_qty': resolvedQty,
    'notes': notes,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory Claim.fromMap(
    Map<String, dynamic> map, {
    List<ClaimResolution> resolutions = const [],
  }) => Claim(
    id: map['id'] as int?,
    claimCode: map['claim_code'] as String,
    returnId: map['return_id'] as int,
    returnCode: map['return_code'] as String?,
    returnDate: map['return_date'] as String?,
    returnReason: map['return_reason'] as String?,
    supplierId: map['supplier_id'] as int,
    supplierName: map['supplier_name'] as String?,
    productSummaryEn: map['product_summary_en'] as String?,
    productSummaryBn: map['product_summary_bn'] as String?,
    claimType: map['claim_type'] as String,
    status: map['status'] as String,
    expectedAmountPoisha: map['expected_amount_poisha'] as int? ?? 0,
    resolvedAmountPoisha: map['resolved_amount_poisha'] as int? ?? 0,
    expectedQty: (map['expected_qty'] as num?)?.toDouble() ?? 0,
    resolvedQty: (map['resolved_qty'] as num?)?.toDouble() ?? 0,
    notes: map['notes'] as String?,
    createdAt: map['created_at'] as String,
    updatedAt: map['updated_at'] as String,
    resolutions: resolutions,
  );
}

class SupplierCreditAdjustment {
  final int? id;
  final int supplierId;
  final int? claimId;
  final int? relatedPurchaseId;
  final String adjustmentDate;
  final int amountPoisha;
  final String? referenceNumber;
  final String? notes;
  final String createdAt;

  const SupplierCreditAdjustment({
    this.id,
    required this.supplierId,
    this.claimId,
    this.relatedPurchaseId,
    required this.adjustmentDate,
    required this.amountPoisha,
    this.referenceNumber,
    this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'supplier_id': supplierId,
    'claim_id': claimId,
    'related_purchase_id': relatedPurchaseId,
    'adjustment_date': adjustmentDate,
    'amount_poisha': amountPoisha,
    'reference_number': referenceNumber,
    'notes': notes,
    'created_at': createdAt,
  };

  factory SupplierCreditAdjustment.fromMap(Map<String, dynamic> map) =>
      SupplierCreditAdjustment(
        id: map['id'] as int?,
        supplierId: map['supplier_id'] as int,
        claimId: map['claim_id'] as int?,
        relatedPurchaseId: map['related_purchase_id'] as int?,
        adjustmentDate: map['adjustment_date'] as String,
        amountPoisha: map['amount_poisha'] as int,
        referenceNumber: map['reference_number'] as String?,
        notes: map['notes'] as String?,
        createdAt: map['created_at'] as String,
      );
}
