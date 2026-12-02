import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/utils/app_exceptions.dart';

class BackupService {
  BackupService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  static const List<String> tableOrder = [
    'suppliers',
    'categories',
    'products',
    'purchases',
    'purchase_items',
    'purchase_payments',
    'returns',
    'return_items',
    'claims',
    'claim_resolutions',
    'inventory_movements',
    'supplier_credit_adjustments',
    'settings',
  ];

  static const Map<String, List<String>> requiredColumns = {
    'suppliers': ['id', 'supplier_code', 'name', 'created_at', 'updated_at'],
    'categories': ['id', 'name_en', 'created_at'],
    'products': [
      'id',
      'product_code',
      'name_en',
      'unit',
      'current_stock',
      'created_at',
      'updated_at',
    ],
    'purchases': [
      'id',
      'purchase_code',
      'supplier_id',
      'purchase_date',
      'purchase_type',
      'payment_method',
      'total_amount_poisha',
    ],
    'purchase_items': [
      'id',
      'purchase_id',
      'product_id',
      'quantity',
      'unit',
      'unit_price_poisha',
      'line_total_poisha',
    ],
    'purchase_payments': [
      'id',
      'supplier_id',
      'payment_date',
      'amount_poisha',
      'payment_method',
    ],
    'returns': [
      'id',
      'return_code',
      'supplier_id',
      'purchase_id',
      'return_date',
      'return_reason',
      'claim_type',
    ],
    'return_items': [
      'id',
      'return_id',
      'purchase_item_id',
      'product_id',
      'return_qty',
      'return_value_poisha',
    ],
    'claims': [
      'id',
      'claim_code',
      'return_id',
      'supplier_id',
      'claim_type',
      'status',
    ],
    'claim_resolutions': [
      'id',
      'claim_id',
      'resolution_type',
      'resolution_date',
    ],
    'inventory_movements': [
      'id',
      'product_id',
      'movement_type',
      'quantity_delta',
      'balance_after',
      'movement_date',
    ],
    'supplier_credit_adjustments': [
      'id',
      'supplier_id',
      'adjustment_date',
      'amount_poisha',
    ],
    'settings': ['key', 'value', 'updated_at'],
  };

  Future<Map<String, dynamic>> buildBackupPayload() async {
    final db = await _dbHelper.database;
    final tables = <String, List<Map<String, dynamic>>>{};
    for (final table in tableOrder) {
      tables[table] = await db.query(table);
    }
    return {
      'app': AppConstants.appName,
      'schema_version': AppConstants.databaseVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'tables': tables,
    };
  }

  Future<String> exportBackupToLocalFile({String? customDirectory}) async {
    final payload = await buildBackupPayload();
    final jsonString = const JsonEncoder.withIndent('  ').convert(payload);

    final String dirPath;
    if (customDirectory != null) {
      dirPath = customDirectory;
    } else {
      final dir = await getApplicationDocumentsDirectory();
      dirPath = dir.path;
    }

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final filePath = p.join(dirPath, 'stockreturn_bd_backup_$timestamp.json');
    final file = File(filePath);
    await file.writeAsString(jsonString, flush: true);
    return filePath;
  }

  /// Validates and restores a local JSON backup inside a transaction,
  /// preserving foreign-key relationships in parent-before-child order.
  Future<void> restoreFromJsonString(String jsonContent) async {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonContent);
    } catch (_) {
      throw const BusinessRuleException('err_required', 'Invalid JSON format');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BusinessRuleException(
        'err_required',
        'Backup root must be a JSON object',
      );
    }
    if (decoded['app'] != AppConstants.appName &&
        decoded['app'] != 'StockReturn BD') {
      throw const BusinessRuleException(
        'err_required',
        'Not a StockReturn backup file',
      );
    }
    final schemaVersion = decoded['schema_version'];
    if (schemaVersion is! int || schemaVersion > AppConstants.databaseVersion) {
      throw const BusinessRuleException(
        'err_required',
        'Unsupported backup schema version',
      );
    }

    final tablesRaw = decoded['tables'];
    if (tablesRaw is! Map<String, dynamic>) {
      throw const BusinessRuleException(
        'err_required',
        'Missing tables section in backup',
      );
    }

    // Validate all required tables & columns before modifying the database
    for (final table in tableOrder) {
      final rows = tablesRaw[table];
      if (rows is! List) {
        throw BusinessRuleException(
          'err_required',
          'Missing or invalid table: $table',
        );
      }
      final reqCols = requiredColumns[table] ?? [];
      for (final row in rows) {
        if (row is! Map<String, dynamic>) {
          throw BusinessRuleException(
            'err_required',
            'Invalid row structure in $table',
          );
        }
        for (final col in reqCols) {
          if (!row.containsKey(col) || row[col] == null) {
            throw BusinessRuleException(
              'err_required',
              'Missing $col in $table',
            );
          }
        }
      }
    }

    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      // Delete in reverse foreign-key order
      for (final table in tableOrder.reversed) {
        await txn.delete(table);
      }

      // Insert in parent-first order
      for (final table in tableOrder) {
        final rows = tablesRaw[table] as List;
        for (final row in rows) {
          await txn.insert(table, Map<String, Object?>.from(row as Map));
        }
      }
    });
  }

  Future<void> restoreFromFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const BusinessRuleException('err_required', 'File does not exist');
    }
    final content = await file.readAsString();
    await restoreFromJsonString(content);
  }
}
