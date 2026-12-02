import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:stock_return_bd/core/database/database_helper.dart';
import 'package:stock_return_bd/core/utils/app_exceptions.dart';
import 'package:stock_return_bd/models/ledger_and_dashboard.dart';
import 'package:stock_return_bd/models/product.dart';
import 'package:stock_return_bd/models/supplier.dart';
import 'package:stock_return_bd/services/backup_service.dart';
import 'package:stock_return_bd/services/pdf_service.dart';
import 'package:stock_return_bd/services/product_service.dart';
import 'package:stock_return_bd/services/settings_service.dart';
import 'package:stock_return_bd/services/supplier_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late SupplierService supplierService;
  late ProductService productService;
  late BackupService backupService;
  late SettingsService settingsService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('stock_return_bd_bk_');
    final dbPath = p.join(tempDir.path, 'test.db');
    await DatabaseHelper.instance.resetConnection();
    DatabaseHelper.instance.configureForTesting(dbPath: dbPath);

    supplierService = SupplierService();
    productService = ProductService();
    backupService = BackupService();
    settingsService = SettingsService();
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetConnection();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('PDF generation with bundled Bengali font succeeds offline', () async {
    const settings = AppSettings(
      businessName: 'মায়ের দোয়া স্টোর',
      businessAddress: 'মিরপুর ১০, ঢাকা',
      businessPhone: '01711000000',
      language: 'bn',
    );

    final bytes = await PdfService.generateReportPdf(
      settings: settings,
      reportTitle: 'সরবরাহকারী ভিত্তিক ফেরত রিপোর্ট',
      dateRangeLabel: '০১/১১/২০২৬ - ২৭/১১/২০২৬',
      headers: ['সরবরাহকারী', 'পণ্য', 'মোট টাকা'],
      rows: [
        ['করিম ট্রেডার্স', 'মিনিকেট চাল', '৳১,২৫,০০০'],
      ],
      totalSummaryLabel: 'মোট টাকা: ৳১,২৫,০০০',
    );

    expect(bytes.length, greaterThan(1000));
    // PDF magic header "%PDF-"
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test(
    'Local backup export, validation, and restore preserves all records',
    () async {
      final now = DateTime.now().toIso8601String();
      await supplierService.createSupplier(
        Supplier(
          supplierCode: '',
          name: 'Dhaka Enterprise',
          phone: '01799887766',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final cats = await productService.getCategories();
      await productService.createProduct(
        Product(
          productCode: '',
          nameEn: 'Soap Bar',
          nameBn: 'সাবান',
          categoryId: cats.first.id,
          unit: 'piece',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await settingsService.saveSettings(
        const AppSettings(businessName: 'Bismillah Store', language: 'bn'),
      );

      final backupPath = await backupService.exportBackupToLocalFile(
        customDirectory: tempDir.path,
      );
      expect(await File(backupPath).exists(), isTrue);

      // Invalid backup must be rejected
      await expectLater(
        () => backupService.restoreFromJsonString('{"app":"OtherApp"}'),
        throwsA(isA<BusinessRuleException>()),
      );

      // Wipe suppliers/products in a fresh DB and restore from backup file
      await DatabaseHelper.instance.resetConnection();
      final freshDbPath = p.join(tempDir.path, 'restored.db');
      DatabaseHelper.instance.configureForTesting(dbPath: freshDbPath);

      await backupService.restoreFromFile(backupPath);

      final restoredSuppliers = await supplierService.getSuppliers();
      expect(restoredSuppliers.length, 1);
      expect(restoredSuppliers.first.name, 'Dhaka Enterprise');

      final restoredProducts = await productService.getProducts();
      expect(restoredProducts.length, 1);
      expect(restoredProducts.first.nameBn, 'সাবান');

      final restoredSettings = await settingsService.loadSettings();
      expect(restoredSettings.businessName, 'Bismillah Store');
      expect(restoredSettings.language, 'bn');
    },
  );
}
