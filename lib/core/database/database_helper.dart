import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../constants/app_constants.dart';

class DatabaseHelper {
  DatabaseHelper._internal();

  static final DatabaseHelper instance = DatabaseHelper._internal();

  Database? _database;
  String? _overridePath;

  /// Allows unit/integration tests to point to an in-memory or temp database.
  void configureForTesting({String? dbPath}) {
    _overridePath = dbPath;
  }

  Future<void> resetConnection() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final String dbPath;
    if (_overridePath != null) {
      dbPath = _overridePath!;
    } else {
      final dir = await getApplicationDocumentsDirectory();
      dbPath = p.join(dir.path, AppConstants.databaseName);
    }

    return openDatabase(
      dbPath,
      version: AppConstants.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      await txn.execute('''
        CREATE TABLE suppliers (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          supplier_code TEXT NOT NULL UNIQUE,
          name TEXT NOT NULL,
          company_name TEXT,
          representative_name TEXT,
          phone TEXT,
          alt_phone TEXT,
          address TEXT,
          district TEXT,
          upazila TEXT,
          market_location TEXT,
          email TEXT,
          notes TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE categories (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name_en TEXT NOT NULL UNIQUE,
          name_bn TEXT,
          is_custom INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE products (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          product_code TEXT NOT NULL UNIQUE,
          name_en TEXT NOT NULL,
          name_bn TEXT,
          sku TEXT,
          barcode TEXT,
          category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
          brand TEXT,
          unit TEXT NOT NULL,
          min_stock REAL NOT NULL DEFAULT 0,
          current_stock REAL NOT NULL DEFAULT 0,
          description TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE purchases (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          purchase_code TEXT NOT NULL UNIQUE,
          supplier_id INTEGER NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
          purchase_date TEXT NOT NULL,
          invoice_number TEXT,
          mushak_reference TEXT,
          purchase_type TEXT NOT NULL,
          payment_method TEXT NOT NULL,
          subtotal_poisha INTEGER NOT NULL DEFAULT 0,
          discount_poisha INTEGER NOT NULL DEFAULT 0,
          vat_percent REAL NOT NULL DEFAULT 0,
          vat_amount_poisha INTEGER NOT NULL DEFAULT 0,
          total_amount_poisha INTEGER NOT NULL DEFAULT 0,
          notes TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE purchase_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          purchase_id INTEGER NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
          quantity REAL NOT NULL,
          unit TEXT NOT NULL,
          unit_price_poisha INTEGER NOT NULL,
          discount_poisha INTEGER NOT NULL DEFAULT 0,
          vat_percent REAL NOT NULL DEFAULT 0,
          vat_amount_poisha INTEGER NOT NULL DEFAULT 0,
          line_total_poisha INTEGER NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE purchase_payments (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          supplier_id INTEGER NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
          purchase_id INTEGER REFERENCES purchases(id) ON DELETE CASCADE,
          payment_date TEXT NOT NULL,
          amount_poisha INTEGER NOT NULL,
          payment_method TEXT NOT NULL,
          reference_number TEXT,
          notes TEXT,
          created_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE returns (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          return_code TEXT NOT NULL UNIQUE,
          supplier_id INTEGER NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
          purchase_id INTEGER NOT NULL REFERENCES purchases(id) ON DELETE RESTRICT,
          invoice_reference TEXT,
          return_date TEXT NOT NULL,
          return_reason TEXT NOT NULL,
          claim_type TEXT NOT NULL,
          total_return_value_poisha INTEGER NOT NULL DEFAULT 0,
          total_return_qty REAL NOT NULL DEFAULT 0,
          notes TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE return_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          return_id INTEGER NOT NULL REFERENCES returns(id) ON DELETE CASCADE,
          purchase_item_id INTEGER NOT NULL REFERENCES purchase_items(id) ON DELETE RESTRICT,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
          purchased_qty REAL NOT NULL,
          previously_returned_qty REAL NOT NULL DEFAULT 0,
          return_qty REAL NOT NULL,
          unit_price_poisha INTEGER NOT NULL,
          return_value_poisha INTEGER NOT NULL,
          condition_note TEXT,
          notes TEXT
        )
      ''');

      await txn.execute('''
        CREATE TABLE claims (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          claim_code TEXT NOT NULL UNIQUE,
          return_id INTEGER NOT NULL UNIQUE REFERENCES returns(id) ON DELETE CASCADE,
          supplier_id INTEGER NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
          claim_type TEXT NOT NULL,
          status TEXT NOT NULL,
          expected_amount_poisha INTEGER NOT NULL DEFAULT 0,
          resolved_amount_poisha INTEGER NOT NULL DEFAULT 0,
          expected_qty REAL NOT NULL DEFAULT 0,
          resolved_qty REAL NOT NULL DEFAULT 0,
          notes TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE claim_resolutions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          claim_id INTEGER NOT NULL REFERENCES claims(id) ON DELETE CASCADE,
          resolution_type TEXT NOT NULL,
          resolution_date TEXT NOT NULL,
          amount_poisha INTEGER NOT NULL DEFAULT 0,
          quantity REAL NOT NULL DEFAULT 0,
          payment_method TEXT,
          reference_number TEXT,
          notes TEXT,
          created_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE inventory_movements (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
          movement_type TEXT NOT NULL,
          quantity_delta REAL NOT NULL,
          balance_after REAL NOT NULL,
          reference_type TEXT NOT NULL,
          reference_id INTEGER,
          reason TEXT,
          notes TEXT,
          movement_date TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE supplier_credit_adjustments (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          supplier_id INTEGER NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
          claim_id INTEGER REFERENCES claims(id) ON DELETE SET NULL,
          related_purchase_id INTEGER REFERENCES purchases(id) ON DELETE SET NULL,
          adjustment_date TEXT NOT NULL,
          amount_poisha INTEGER NOT NULL,
          reference_number TEXT,
          notes TEXT,
          created_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      // Indexes for fast search, filtering, and joins
      await txn.execute(
        'CREATE INDEX idx_suppliers_name ON suppliers(name, company_name)',
      );
      await txn.execute('CREATE INDEX idx_suppliers_phone ON suppliers(phone)');
      await txn.execute(
        'CREATE INDEX idx_products_name ON products(name_en, name_bn)',
      );
      await txn.execute('CREATE INDEX idx_products_sku ON products(sku)');
      await txn.execute(
        'CREATE INDEX idx_products_barcode ON products(barcode)',
      );
      await txn.execute(
        'CREATE INDEX idx_purchases_supplier ON purchases(supplier_id, purchase_date)',
      );
      await txn.execute(
        'CREATE INDEX idx_purchase_items_purchase ON purchase_items(purchase_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_purchase_items_product ON purchase_items(product_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_purchase_payments_supplier ON purchase_payments(supplier_id, purchase_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_returns_supplier_purchase ON returns(supplier_id, purchase_id, return_date)',
      );
      await txn.execute(
        'CREATE INDEX idx_return_items_return ON return_items(return_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_return_items_pitem ON return_items(purchase_item_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_claims_status ON claims(supplier_id, status, claim_type)',
      );
      await txn.execute(
        'CREATE INDEX idx_claim_resolutions_claim ON claim_resolutions(claim_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_inventory_movements_product ON inventory_movements(product_id, movement_date)',
      );
      await txn.execute(
        'CREATE INDEX idx_credit_adjustments_supplier ON supplier_credit_adjustments(supplier_id, claim_id)',
      );

      // Seed default categories
      final now = DateTime.now().toIso8601String();
      for (final cat in AppConstants.defaultCategories) {
        await txn.insert('categories', {
          'name_en': cat['en'],
          'name_bn': cat['bn'],
          'is_custom': 0,
          'created_at': now,
        });
      }

      // Seed default settings
      final defaultSettings = {
        'business_name': 'StockReturn Shop',
        'business_address': 'Dhaka, Bangladesh',
        'business_phone': '',
        'currency': AppConstants.currencyCode,
        'language': 'en',
        'date_format': AppConstants.dateFormatDMY,
        'theme_mode': 'light',
      };
      for (final entry in defaultSettings.entries) {
        await txn.insert('settings', {
          'key': entry.key,
          'value': entry.value,
          'updated_at': now,
        });
      }
    });
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Future schema migrations go here based on oldVersion -> newVersion
  }
}
