class CategoryModel {
  final int? id;
  final String nameEn;
  final String? nameBn;
  final bool isCustom;
  final String createdAt;

  const CategoryModel({
    this.id,
    required this.nameEn,
    this.nameBn,
    this.isCustom = false,
    required this.createdAt,
  });

  String displayName({bool isBangla = false}) {
    if (isBangla && nameBn != null && nameBn!.trim().isNotEmpty) {
      return nameBn!;
    }
    return nameEn;
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'name_en': nameEn,
    'name_bn': nameBn,
    'is_custom': isCustom ? 1 : 0,
    'created_at': createdAt,
  };

  factory CategoryModel.fromMap(Map<String, dynamic> map) => CategoryModel(
    id: map['id'] as int?,
    nameEn: map['name_en'] as String,
    nameBn: map['name_bn'] as String?,
    isCustom: (map['is_custom'] as int? ?? 0) == 1,
    createdAt: map['created_at'] as String,
  );
}

class Product {
  final int? id;
  final String productCode;
  final String nameEn;
  final String? nameBn;
  final String? sku;
  final String? barcode;
  final int? categoryId;
  final String? categoryNameEn;
  final String? categoryNameBn;
  final String? brand;
  final String unit;
  final double minStock;
  final double currentStock;
  final String? description;
  final String createdAt;
  final String updatedAt;

  const Product({
    this.id,
    required this.productCode,
    required this.nameEn,
    this.nameBn,
    this.sku,
    this.barcode,
    this.categoryId,
    this.categoryNameEn,
    this.categoryNameBn,
    this.brand,
    required this.unit,
    this.minStock = 0,
    this.currentStock = 0,
    this.description,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isLowStock => currentStock <= minStock;

  String displayName({bool isBangla = false}) {
    if (isBangla && nameBn != null && nameBn!.trim().isNotEmpty) {
      return nameBn!;
    }
    return nameEn;
  }

  String categoryLabel({bool isBangla = false}) {
    if (isBangla &&
        categoryNameBn != null &&
        categoryNameBn!.trim().isNotEmpty) {
      return categoryNameBn!;
    }
    return categoryNameEn ?? '';
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'product_code': productCode,
    'name_en': nameEn,
    'name_bn': nameBn,
    'sku': sku,
    'barcode': barcode,
    'category_id': categoryId,
    'brand': brand,
    'unit': unit,
    'min_stock': minStock,
    'current_stock': currentStock,
    'description': description,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory Product.fromMap(Map<String, dynamic> map) => Product(
    id: map['id'] as int?,
    productCode: map['product_code'] as String,
    nameEn: map['name_en'] as String,
    nameBn: map['name_bn'] as String?,
    sku: map['sku'] as String?,
    barcode: map['barcode'] as String?,
    categoryId: map['category_id'] as int?,
    categoryNameEn: map['category_name_en'] as String?,
    categoryNameBn: map['category_name_bn'] as String?,
    brand: map['brand'] as String?,
    unit: map['unit'] as String,
    minStock: (map['min_stock'] as num?)?.toDouble() ?? 0,
    currentStock: (map['current_stock'] as num?)?.toDouble() ?? 0,
    description: map['description'] as String?,
    createdAt: map['created_at'] as String,
    updatedAt: map['updated_at'] as String,
  );

  Product copyWith({
    int? id,
    String? productCode,
    String? nameEn,
    String? nameBn,
    String? sku,
    String? barcode,
    int? categoryId,
    String? categoryNameEn,
    String? categoryNameBn,
    String? brand,
    String? unit,
    double? minStock,
    double? currentStock,
    String? description,
    String? createdAt,
    String? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      productCode: productCode ?? this.productCode,
      nameEn: nameEn ?? this.nameEn,
      nameBn: nameBn ?? this.nameBn,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      categoryId: categoryId ?? this.categoryId,
      categoryNameEn: categoryNameEn ?? this.categoryNameEn,
      categoryNameBn: categoryNameBn ?? this.categoryNameBn,
      brand: brand ?? this.brand,
      unit: unit ?? this.unit,
      minStock: minStock ?? this.minStock,
      currentStock: currentStock ?? this.currentStock,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
