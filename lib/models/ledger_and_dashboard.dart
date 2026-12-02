class InventoryMovement {
  final int? id;
  final int productId;
  final String? productNameEn;
  final String? productNameBn;
  final String? unit;
  final String movementType; // purchase_in, return_out, replacement_in, adjustment_in, adjustment_out, purchase_reversal
  final double quantityDelta;
  final double balanceAfter;
  final String referenceType;
  final int? referenceId;
  final String? reason;
  final String? notes;
  final String movementDate;
  final String createdAt;

  const InventoryMovement({
    this.id,
    required this.productId,
    this.productNameEn,
    this.productNameBn,
    this.unit,
    required this.movementType,
    required this.quantityDelta,
    required this.balanceAfter,
    required this.referenceType,
    this.referenceId,
    this.reason,
    this.notes,
    required this.movementDate,
    required this.createdAt,
  });

  factory InventoryMovement.fromMap(Map<String, dynamic> map) =>
      InventoryMovement(
        id: map['id'] as int?,
        productId: map['product_id'] as int,
        productNameEn: map['product_name_en'] as String?,
        productNameBn: map['product_name_bn'] as String?,
        unit: map['unit'] as String?,
        movementType: map['movement_type'] as String,
        quantityDelta: (map['quantity_delta'] as num).toDouble(),
        balanceAfter: (map['balance_after'] as num).toDouble(),
        referenceType: map['reference_type'] as String,
        referenceId: map['reference_id'] as int?,
        reason: map['reason'] as String?,
        notes: map['notes'] as String?,
        movementDate: map['movement_date'] as String,
        createdAt: map['created_at'] as String,
      );
}

class AppSettings {
  final String businessName;
  final String businessAddress;
  final String businessPhone;
  final String currency;
  final String language; // 'en' or 'bn'
  final String dateFormat;
  final String themeMode; // 'light' or 'dark'

  const AppSettings({
    this.businessName = 'StockReturn Shop',
    this.businessAddress = 'Dhaka, Bangladesh',
    this.businessPhone = '',
    this.currency = 'BDT',
    this.language = 'en',
    this.dateFormat = 'dd/MM/yyyy',
    this.themeMode = 'light',
  });

  bool get isBangla => language == 'bn';
  bool get isDark => themeMode == 'dark';

  AppSettings copyWith({
    String? businessName,
    String? businessAddress,
    String? businessPhone,
    String? currency,
    String? language,
    String? dateFormat,
    String? themeMode,
  }) {
    return AppSettings(
      businessName: businessName ?? this.businessName,
      businessAddress: businessAddress ?? this.businessAddress,
      businessPhone: businessPhone ?? this.businessPhone,
      currency: currency ?? this.currency,
      language: language ?? this.language,
      dateFormat: dateFormat ?? this.dateFormat,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

class SupplierLedgerSummary {
  final int supplierId;
  final int totalPurchasesPoisha;
  final int totalPaymentsPoisha;
  final int totalCreditAdjustmentsPoisha;
  final int totalReturnedValuePoisha;
  final int totalRefundReceivedPoisha;
  final int outstandingRefundPoisha;
  final double outstandingReplacementQty;

  const SupplierLedgerSummary({
    required this.supplierId,
    required this.totalPurchasesPoisha,
    required this.totalPaymentsPoisha,
    required this.totalCreditAdjustmentsPoisha,
    required this.totalReturnedValuePoisha,
    required this.totalRefundReceivedPoisha,
    required this.outstandingRefundPoisha,
    required this.outstandingReplacementQty,
  });

  int get outstandingPayablePoisha =>
      (totalPurchasesPoisha -
              totalPaymentsPoisha -
              totalCreditAdjustmentsPoisha)
          .clamp(0, totalPurchasesPoisha);
}

class LedgerEntry {
  final String date;
  final String
  type; // purchase, payment, return, refund, credit_adjustment, replacement
  final String title;
  final String? subtitle;
  final int? debitPoisha;
  final int? creditPoisha;
  final double? quantity;
  final String? paymentMethod;
  final String? reference;

  const LedgerEntry({
    required this.date,
    required this.type,
    required this.title,
    this.subtitle,
    this.debitPoisha,
    this.creditPoisha,
    this.quantity,
    this.paymentMethod,
    this.reference,
  });
}

class DashboardSummary {
  final int totalSuppliers;
  final int totalProducts;
  final int totalPurchasesCount;
  final int totalPurchasesPoisha;
  final int totalReturnsCount;
  final int totalReturnsPoisha;
  final int pendingClaimsCount;
  final int pendingRefundPoisha;
  final double pendingReplacementQty;

  const DashboardSummary({
    this.totalSuppliers = 0,
    this.totalProducts = 0,
    this.totalPurchasesCount = 0,
    this.totalPurchasesPoisha = 0,
    this.totalReturnsCount = 0,
    this.totalReturnsPoisha = 0,
    this.pendingClaimsCount = 0,
    this.pendingRefundPoisha = 0,
    this.pendingReplacementQty = 0,
  });
}

class RecentActivityItem {
  final String type; // purchase, return, refund, replacement
  final String date;
  final String title;
  final String subtitle;
  final int? amountPoisha;
  final double? quantity;
  final int referenceId;

  const RecentActivityItem({
    required this.type,
    required this.date,
    required this.title,
    required this.subtitle,
    this.amountPoisha,
    this.quantity,
    required this.referenceId,
  });
}
