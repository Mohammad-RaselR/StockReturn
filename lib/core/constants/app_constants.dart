class AppConstants {
  AppConstants._();

  static const String appName = 'StockReturn';
  static const String appVersion = '1.0.0';
  static const String currencySymbol = '৳';
  static const String currencyCode = 'BDT';
  static const int databaseVersion = 1;
  static const String databaseName = 'stock_return_bd.db';

  // Purchase types
  static const List<String> purchaseTypes = [
    'cash',
    'credit',
    'partial',
    'other',
  ];

  // Payment methods (manual recordkeeping only)
  static const List<String> paymentMethods = [
    'cash',
    'bkash',
    'nagad',
    'rocket',
    'bank_transfer',
    'cheque',
    'other',
  ];

  // Return reasons
  static const List<String> returnReasons = [
    'damaged',
    'expired',
    'defective',
    'incorrect_goods',
    'wrong_quantity',
    'poor_quality',
    'damaged_packaging',
    'other',
  ];

  // Claim types
  static const List<String> claimTypes = [
    'cash_refund',
    'product_replacement',
    'credit_adjustment',
    'pending_decision',
  ];

  // Claim statuses
  static const List<String> claimStatuses = [
    'submitted',
    'waiting_supplier',
    'approved',
    'partially_resolved',
    'fully_resolved',
    'rejected',
    'cancelled',
  ];

  // Measurement units (stored as canonical keys or custom text)
  static const List<String> defaultUnits = [
    'piece',
    'packet',
    'box',
    'carton',
    'dozen',
    'kg',
    'gram',
    'litre',
    'ml',
    'bag',
    'bottle',
    'roll',
    'set',
  ];

  // Default product categories
  static const List<Map<String, String>> defaultCategories = [
    {'en': 'Food and Grocery', 'bn': 'খাদ্য ও মুদি'},
    {'en': 'Beverages', 'bn': 'পানীয়'},
    {'en': 'Personal Care', 'bn': 'ব্যক্তিগত যত্ন'},
    {'en': 'Cosmetics', 'bn': 'প্রসাধনী'},
    {'en': 'Medicine', 'bn': 'ওষুধ'},
    {'en': 'Electronics', 'bn': 'ইলেকট্রনিক্স'},
    {'en': 'Stationery', 'bn': 'স্টেশনারি'},
    {'en': 'Hardware', 'bn': 'হার্ডওয়্যার'},
    {'en': 'Household', 'bn': 'গৃহস্থালি'},
    {'en': 'Other', 'bn': 'অন্যান্য'},
  ];

  // Date format options
  static const String dateFormatDMY = 'dd/MM/yyyy';
  static const String dateFormatDashes = 'dd-MM-yyyy';
  static const String dateFormatMedium = 'dd MMM yyyy';

  static const List<String> dateFormats = [
    dateFormatDMY,
    dateFormatDashes,
    dateFormatMedium,
  ];
}
