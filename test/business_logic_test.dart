import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:stock_return_bd/core/database/database_helper.dart';
import 'package:stock_return_bd/core/utils/app_exceptions.dart';
import 'package:stock_return_bd/core/utils/currency_formatter.dart';
import 'package:stock_return_bd/core/utils/validators.dart';
import 'package:stock_return_bd/models/product.dart';
import 'package:stock_return_bd/models/purchase.dart';
import 'package:stock_return_bd/models/return_model.dart';
import 'package:stock_return_bd/models/supplier.dart';
import 'package:stock_return_bd/services/claim_service.dart';
import 'package:stock_return_bd/services/dashboard_service.dart';
import 'package:stock_return_bd/services/inventory_service.dart';
import 'package:stock_return_bd/services/ledger_service.dart';
import 'package:stock_return_bd/services/product_service.dart';
import 'package:stock_return_bd/services/purchase_service.dart';
import 'package:stock_return_bd/services/report_service.dart';
import 'package:stock_return_bd/services/return_service.dart';
import 'package:stock_return_bd/services/supplier_service.dart';

void main() {
  late Directory tempDir;
  late SupplierService supplierService;
  late ProductService productService;
  late PurchaseService purchaseService;
  late ReturnService returnService;
  late ClaimService claimService;
  late InventoryService inventoryService;
  late LedgerService ledgerService;
  late DashboardService dashboardService;
  late ReportService reportService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('stock_return_bd_test_');
    final dbPath = p.join(tempDir.path, 'test.db');
    await DatabaseHelper.instance.resetConnection();
    DatabaseHelper.instance.configureForTesting(dbPath: dbPath);

    supplierService = SupplierService();
    productService = ProductService();
    purchaseService = PurchaseService();
    returnService = ReturnService();
    claimService = ClaimService();
    inventoryService = InventoryService();
    ledgerService = LedgerService();
    dashboardService = DashboardService();
    reportService = ReportService();
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetConnection();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('BDT South Asian currency formatting and poisha parsing', () {
    expect(CurrencyFormatter.formatPoisha(150000), '৳1,500');
    expect(CurrencyFormatter.formatPoisha(1250000), '৳12,500');
    expect(CurrencyFormatter.formatPoisha(12500000), '৳1,25,000');
    expect(CurrencyFormatter.formatPoisha(100000000), '৳10,00,000');
    expect(
      CurrencyFormatter.formatPoisha(12500000, isBangla: true),
      '৳১,২৫,০০০',
    );
    expect(CurrencyFormatter.parseTakaToPoisha('৳1,25,000.50'), 12500050);
    expect(CurrencyFormatter.parseTakaToPoisha('৫০০০'), 500000);
  });

  test('Bangladesh phone number validation', () {
    expect(Validators.isValidBdPhone(''), isTrue);
    expect(Validators.isValidBdPhone('01712345678'), isTrue);
    expect(Validators.isValidBdPhone('+8801812345678'), isTrue);
    expect(Validators.isValidBdPhone('8801912345678'), isTrue);
    expect(Validators.isValidBdPhone('01212345678'), isFalse);
    expect(Validators.isValidBdPhone('0171234'), isFalse);
  });

  test(
    'Supplier and Product CRUD with Bangla/English search and safe delete',
    () async {
      final now = DateTime.now().toIso8601String();
      final supId = await supplierService.createSupplier(
        Supplier(
          supplierCode: '',
          name: 'Rahman Traders',
          companyName: 'Rahman Wholesale',
          phone: '01711223344',
          district: 'Dhaka',
          marketLocation: 'Chawkbazar',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final supList = await supplierService.getSuppliers(query: 'Chawkbazar');
      expect(supList.length, 1);
      expect(supList.first.supplierCode, 'SUP-0001');

      final cats = await productService.getCategories();
      expect(cats.isNotEmpty, isTrue);

      final prdId = await productService.createProduct(
        Product(
          productCode: '',
          nameEn: 'Miniket Rice 5kg',
          nameBn: 'মিনিকেট চাল ৫ কেজি',
          sku: 'RICE-005',
          barcode: '8901234567890',
          categoryId: cats.first.id,
          unit: 'packet',
          minStock: 10,
          createdAt: now,
          updatedAt: now,
        ),
      );

      // Search by Bangla name and barcode
      final bnSearch = await productService.getProducts(query: 'মিনিকেট');
      expect(bnSearch.length, 1);
      final barcodeSearch = await productService.getProducts(
        query: '8901234567890',
      );
      expect(barcodeSearch.length, 1);

      // Create a purchase so supplier and product are linked
      await purchaseService.createPurchase(
        purchase: Purchase(
          purchaseCode: '',
          supplierId: supId,
          purchaseDate: '2026-11-20',
          purchaseType: 'credit',
          paymentMethod: 'cash',
          subtotalPoisha: 500000,
          totalAmountPoisha: 500000,
          createdAt: now,
          updatedAt: now,
        ),
        items: [
          PurchaseItem(
            productId: prdId,
            quantity: 10,
            unit: 'packet',
            unitPricePoisha: 50000,
            lineTotalPoisha: 500000,
          ),
        ],
      );

      // Safe delete must block linked supplier and product
      await expectLater(
        () => supplierService.deleteSupplier(supId),
        throwsA(isA<BusinessRuleException>()),
      );
      await expectLater(
        () => productService.deleteProduct(prdId),
        throwsA(isA<BusinessRuleException>()),
      );
    },
  );

  test('End-to-end BD Shop Scenario: Purchase, Credit Payment, Return Validation, Partial/Full Refund, Replacement, Credit Adjustment, Ledger & Inventory', () async {
    final now = DateTime.now().toIso8601String();
    final supId = await supplierService.createSupplier(
      Supplier(
        supplierCode: '',
        name: 'Karim Distributors',
        companyName: 'Karim Enterprise',
        phone: '+8801811223344',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final cats = await productService.getCategories();
    final prd1Id = await productService.createProduct(
      Product(
        productCode: '',
        nameEn: 'Fresh Milk Powder 500g',
        nameBn: 'গুঁড়া দুধ ৫০০ গ্রাম',
        categoryId: cats.first.id,
        unit: 'packet',
        minStock: 15,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final prd2Id = await productService.createProduct(
      Product(
        productCode: '',
        nameEn: 'Cooking Oil 1L',
        nameBn: 'সয়াবিন তেল ১ লিটার',
        categoryId: cats.first.id,
        unit: 'bottle',
        minStock: 20,
        createdAt: now,
        updatedAt: now,
      ),
    );

    // Purchase 1: 100 packets @ ৳500 = ৳50,000 + 20 bottles @ ৳200 = ৳4,000 => Total ৳54,000
    // Paid initially: ৳20,000 via Bank Transfer
    final purId = await purchaseService.createPurchase(
      purchase: Purchase(
        purchaseCode: '',
        supplierId: supId,
        purchaseDate: '2026-11-10',
        invoiceNumber: 'INV-1001',
        purchaseType: 'partial',
        paymentMethod: 'bank_transfer',
        subtotalPoisha: 5400000,
        totalAmountPoisha: 5400000,
        createdAt: now,
        updatedAt: now,
      ),
      items: [
        const PurchaseItem(
          productId: 1,
          quantity: 100,
          unit: 'packet',
          unitPricePoisha: 50000,
          lineTotalPoisha: 5000000,
        ),
        const PurchaseItem(
          productId: 2,
          quantity: 20,
          unit: 'bottle',
          unitPricePoisha: 20000,
          lineTotalPoisha: 400000,
        ),
      ],
      initialPaidPoisha: 2000000,
    );

    final pDetail = await purchaseService.getPurchaseById(purId);
    expect(pDetail!.paidAmountPoisha, 2000000);
    expect(pDetail.outstandingPoisha, 3400000);

    // Stock after purchase: prd1 = 100, prd2 = 20
    expect((await productService.getProductById(prd1Id))!.currentStock, 100);
    expect((await productService.getProductById(prd2Id))!.currentStock, 20);

    // Payment against purchase: ৳10,000 via bKash (total paid ৳30,000, due ৳24,000)
    await purchaseService.recordPayment(
      PurchasePayment(
        supplierId: supId,
        purchaseId: purId,
        paymentDate: '2026-11-12',
        amountPoisha: 1000000,
        paymentMethod: 'bkash',
        referenceNumber: 'BKX9988',
        createdAt: now,
      ),
    );

    // Over-payment must fail
    await expectLater(
      () => purchaseService.recordPayment(
        PurchasePayment(
          supplierId: supId,
          purchaseId: purId,
          paymentDate: '2026-11-12',
          amountPoisha: 2500000,
          paymentMethod: 'cash',
          createdAt: now,
        ),
      ),
      throwsA(isA<BusinessRuleException>()),
    );

    final purItem1 = pDetail.items.firstWhere((i) => i.productId == prd1Id);
    final purItem2 = pDetail.items.firstWhere((i) => i.productId == prd2Id);

    // Return 1 (Cash Refund): 10 packets of prd1 @ ৳500 = ৳5,000
    final ret1 = await returnService.createReturn(
      supplierId: supId,
      purchaseId: purId,
      returnDate: '2026-11-15',
      returnReason: 'damaged',
      claimType: 'cash_refund',
      items: [
        ReturnItem(
          purchaseItemId: purItem1.id!,
          productId: prd1Id,
          purchasedQty: 100,
          returnQty: 10,
          unitPricePoisha: 50000,
          returnValuePoisha: 500000,
        ),
      ],
    );

    // Stock of prd1 must drop from 100 -> 90
    expect((await productService.getProductById(prd1Id))!.currentStock, 90);

    // Attempt over-return on purItem1 (91 > 90 eligible) must fail
    await expectLater(
      () => returnService.createReturn(
        supplierId: supId,
        purchaseId: purId,
        returnDate: '2026-11-15',
        returnReason: 'expired',
        claimType: 'cash_refund',
        items: [
          ReturnItem(
            purchaseItemId: purItem1.id!,
            productId: prd1Id,
            purchasedQty: 100,
            returnQty: 91,
            unitPricePoisha: 50000,
            returnValuePoisha: 4550000,
          ),
        ],
      ),
      throwsA(isA<BusinessRuleException>()),
    );

    // Partial refund ৳2,000 via bKash
    await claimService.recordRefund(
      claimId: ret1.claimId,
      amountPoisha: 200000,
      refundDate: '2026-11-16',
      paymentMethod: 'bkash',
      referenceNumber: 'TXN-1122',
    );
    var claim1 = await claimService.getClaimById(ret1.claimId);
    expect(claim1!.expectedAmountPoisha, 500000);
    expect(claim1.resolvedAmountPoisha, 200000);
    expect(claim1.outstandingAmountPoisha, 300000);
    expect(claim1.status, 'partially_resolved');

    // Attempt refund > ৳3,000 must fail
    await expectLater(
      () => claimService.recordRefund(
        claimId: ret1.claimId,
        amountPoisha: 350000,
        refundDate: '2026-11-17',
        paymentMethod: 'cash',
      ),
      throwsA(isA<BusinessRuleException>()),
    );

    // Complete refund ৳3,000 in Cash
    await claimService.recordRefund(
      claimId: ret1.claimId,
      amountPoisha: 300000,
      refundDate: '2026-11-18',
      paymentMethod: 'cash',
    );
    claim1 = await claimService.getClaimById(ret1.claimId);
    expect(claim1!.outstandingAmountPoisha, 0);
    expect(claim1.status, 'fully_resolved');
    // Refunds must NOT affect stock
    expect((await productService.getProductById(prd1Id))!.currentStock, 90);

    // Return 2 (Product Replacement): 10 packets of prd1
    final ret2 = await returnService.createReturn(
      supplierId: supId,
      purchaseId: purId,
      returnDate: '2026-11-19',
      returnReason: 'expired',
      claimType: 'product_replacement',
      items: [
        ReturnItem(
          purchaseItemId: purItem1.id!,
          productId: prd1Id,
          purchasedQty: 100,
          returnQty: 10,
          unitPricePoisha: 50000,
          returnValuePoisha: 500000,
        ),
      ],
    );
    expect((await productService.getProductById(prd1Id))!.currentStock, 80);

    // Receive partial replacement: 6 packets
    await claimService.recordReplacement(
      claimId: ret2.claimId,
      quantityReceived: 6,
      dateReceived: '2026-11-20',
    );
    var claim2 = await claimService.getClaimById(ret2.claimId);
    expect(claim2!.outstandingQty, 4);
    expect(claim2.status, 'partially_resolved');
    expect((await productService.getProductById(prd1Id))!.currentStock, 86);

    // Attempt over-replacement (5 > 4) must fail
    await expectLater(
      () => claimService.recordReplacement(
        claimId: ret2.claimId,
        quantityReceived: 5,
        dateReceived: '2026-11-21',
      ),
      throwsA(isA<BusinessRuleException>()),
    );

    // Receive remaining 4 packets
    await claimService.recordReplacement(
      claimId: ret2.claimId,
      quantityReceived: 4,
      dateReceived: '2026-11-21',
    );
    claim2 = await claimService.getClaimById(ret2.claimId);
    expect(claim2!.outstandingQty, 0);
    expect(claim2.status, 'fully_resolved');
    expect((await productService.getProductById(prd1Id))!.currentStock, 90);

    // Return 3 (Credit Adjustment): 5 bottles of prd2 @ ৳200 = ৳1,000
    final ret3 = await returnService.createReturn(
      supplierId: supId,
      purchaseId: purId,
      returnDate: '2026-11-22',
      returnReason: 'defective',
      claimType: 'credit_adjustment',
      items: [
        ReturnItem(
          purchaseItemId: purItem2.id!,
          productId: prd2Id,
          purchasedQty: 20,
          returnQty: 5,
          unitPricePoisha: 20000,
          returnValuePoisha: 100000,
        ),
      ],
    );
    await claimService.recordCreditAdjustment(
      claimId: ret3.claimId,
      amountPoisha: 100000,
      adjustmentDate: '2026-11-23',
      relatedPurchaseId: purId,
      referenceNumber: 'CR-ADJ-01',
    );

    // Verify supplier ledger separates payments, refunds, and credit adjustments cleanly
    final ledger = await ledgerService.getSupplierSummary(supId);
    expect(ledger.totalPurchasesPoisha, 5400000);
    expect(ledger.totalPaymentsPoisha, 3000000);
    expect(ledger.totalCreditAdjustmentsPoisha, 100000);
    expect(ledger.outstandingPayablePoisha, 2300000);
    expect(ledger.totalReturnedValuePoisha, 1100000);
    expect(ledger.totalRefundReceivedPoisha, 500000);
    expect(ledger.outstandingRefundPoisha, 0);
    expect(ledger.outstandingReplacementQty, 0);

    // Manual stock adjustment & negative stock prevention
    await inventoryService.recordManualAdjustment(
      productId: prd2Id,
      delta: -5,
      reason: 'Shelf breakage',
      movementDate: '2026-11-24',
    );
    expect((await productService.getProductById(prd2Id))!.currentStock, 10);
    await expectLater(
      () => inventoryService.recordManualAdjustment(
        productId: prd2Id,
        delta: -20,
        reason: 'Invalid deduction',
        movementDate: '2026-11-24',
      ),
      throwsA(isA<BusinessRuleException>()),
    );

    // Deleting purchase with existing returns must be blocked
    await expectLater(
      () => purchaseService.deletePurchase(purId),
      throwsA(isA<BusinessRuleException>()),
    );

    // Dashboard and report consistency
    final dash = await dashboardService.getSummary();
    expect(dash.totalSuppliers, 1);
    expect(dash.totalProducts, 2);
    expect(dash.totalPurchasesPoisha, 5400000);
    expect(dash.totalReturnsPoisha, 1100000);
    expect(dash.pendingClaimsCount, 0);

    final lowStock = await reportService.fetchReportRaw(
      ReportType.lowStock,
      startDate: '2026-11-01',
      endDate: '2026-11-30',
    );
    // prd2 has 10 <= minStock 20
    expect(lowStock.any((r) => r['name_en'] == 'Cooking Oil 1L'), isTrue);
  });
}
