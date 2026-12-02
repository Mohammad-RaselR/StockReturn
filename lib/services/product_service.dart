import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/utils/app_exceptions.dart';
import '../models/product.dart';
import 'code_generator.dart';

class ProductService {
  ProductService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<List<CategoryModel>> getCategories() async {
    final db = await _dbHelper.database;
    final rows = await db.query('categories', orderBy: 'id ASC');
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<CategoryModel> createCategory({
    required String nameEn,
    String? nameBn,
  }) async {
    final db = await _dbHelper.database;
    final cleanEn = nameEn.trim();
    if (cleanEn.isEmpty) {
      throw const BusinessRuleException('err_required');
    }
    final existing = await db.query(
      'categories',
      where: 'LOWER(name_en) = LOWER(?)',
      whereArgs: [cleanEn],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return CategoryModel.fromMap(existing.first);
    }
    final now = DateTime.now().toIso8601String();
    final id = await db.insert('categories', {
      'name_en': cleanEn,
      'name_bn': nameBn?.trim().isEmpty == true ? null : nameBn?.trim(),
      'is_custom': 1,
      'created_at': now,
    });
    return CategoryModel(
      id: id,
      nameEn: cleanEn,
      nameBn: nameBn?.trim(),
      isCustom: true,
      createdAt: now,
    );
  }

  Future<List<String>> getAvailableUnits() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT DISTINCT unit FROM products ORDER BY unit ASC',
    );
    final set = <String>{...AppConstants.defaultUnits};
    for (final row in rows) {
      final u = (row['unit'] as String?)?.trim();
      if (u != null && u.isNotEmpty) set.add(u);
    }
    return set.toList();
  }

  Future<List<Product>> getProducts({
    String? query,
    int? categoryId,
    bool lowStockOnly = false,
  }) async {
    final db = await _dbHelper.database;
    final conditions = <String>[];
    final args = <Object?>[];

    final trimmed = (query ?? '').trim();
    if (trimmed.isNotEmpty) {
      final like = '%$trimmed%';
      conditions.add('''
        (p.name_en LIKE ? OR p.name_bn LIKE ? OR p.sku LIKE ? OR p.barcode LIKE ?
         OR p.brand LIKE ? OR p.product_code LIKE ?)
      ''');
      args.addAll(List.filled(6, like));
    }

    if (categoryId != null) {
      conditions.add('p.category_id = ?');
      args.add(categoryId);
    }

    if (lowStockOnly) {
      conditions.add('p.current_stock <= p.min_stock');
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT p.*, c.name_en AS category_name_en, c.name_bn AS category_name_bn
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      $whereClause
      ORDER BY p.name_en COLLATE NOCASE ASC
    ''', args);

    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> getProductById(int id) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      '''
      SELECT p.*, c.name_en AS category_name_en, c.name_bn AS category_name_bn
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      WHERE p.id = ?
    ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  Future<int> createProduct(Product product) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final code = product.productCode.isNotEmpty
        ? product.productCode
        : await CodeGenerator.nextCode(
            db,
            table: 'products',
            column: 'product_code',
            prefix: 'PRD',
          );
    final toInsert = product.copyWith(
      productCode: code,
      createdAt: product.createdAt.isNotEmpty ? product.createdAt : now,
      updatedAt: now,
    );
    return db.insert('products', toInsert.toMap());
  }

  Future<void> updateProduct(Product product) async {
    if (product.id == null) {
      throw const BusinessRuleException('err_required', 'Missing product ID');
    }
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    // Preserve current_stock from DB so editing metadata never overwrites stock
    final existing = await getProductById(product.id!);
    final map = product
        .copyWith(
          currentStock: existing?.currentStock ?? product.currentStock,
          updatedAt: now,
        )
        .toMap();
    await db.update('products', map, where: 'id = ?', whereArgs: [product.id]);
  }

  Future<void> deleteProduct(int productId) async {
    final db = await _dbHelper.database;
    final linked = await db.rawQuery(
      '''
      SELECT
        (SELECT COUNT(*) FROM purchase_items WHERE product_id = ?) +
        (SELECT COUNT(*) FROM return_items WHERE product_id = ?) +
        (SELECT COUNT(*) FROM inventory_movements WHERE product_id = ?) AS cnt
    ''',
      [productId, productId, productId],
    );

    final count = (linked.first['cnt'] as int?) ?? 0;
    if (count > 0) {
      throw const BusinessRuleException('err_delete_linked');
    }
    await db.delete('products', where: 'id = ?', whereArgs: [productId]);
  }
}
