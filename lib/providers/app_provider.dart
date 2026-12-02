import 'package:flutter/material.dart';

import '../models/claim.dart';
import '../models/ledger_and_dashboard.dart';
import '../services/backup_service.dart';
import '../services/claim_service.dart';
import '../services/dashboard_service.dart';
import '../services/inventory_service.dart';
import '../services/ledger_service.dart';
import '../services/product_service.dart';
import '../services/purchase_service.dart';
import '../services/report_service.dart';
import '../services/return_service.dart';
import '../services/settings_service.dart';
import '../services/supplier_service.dart';

class AppProvider extends ChangeNotifier {
  AppProvider({
    SupplierService? supplierService,
    ProductService? productService,
    PurchaseService? purchaseService,
    ReturnService? returnService,
    ClaimService? claimService,
    InventoryService? inventoryService,
    LedgerService? ledgerService,
    DashboardService? dashboardService,
    ReportService? reportService,
    SettingsService? settingsService,
    BackupService? backupService,
  }) : supplierService = supplierService ?? SupplierService(),
       productService = productService ?? ProductService(),
       purchaseService = purchaseService ?? PurchaseService(),
       returnService = returnService ?? ReturnService(),
       claimService = claimService ?? ClaimService(),
       inventoryService = inventoryService ?? InventoryService(),
       ledgerService = ledgerService ?? LedgerService(),
       dashboardService = dashboardService ?? DashboardService(),
       reportService = reportService ?? ReportService(),
       settingsService = settingsService ?? SettingsService(),
       backupService = backupService ?? BackupService();

  final SupplierService supplierService;
  final ProductService productService;
  final PurchaseService purchaseService;
  final ReturnService returnService;
  final ClaimService claimService;
  final InventoryService inventoryService;
  final LedgerService ledgerService;
  final DashboardService dashboardService;
  final ReportService reportService;
  final SettingsService settingsService;
  final BackupService backupService;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  DashboardSummary _dashboardSummary = const DashboardSummary();
  DashboardSummary get dashboardSummary => _dashboardSummary;

  List<Claim> _pendingClaims = [];
  List<Claim> get pendingClaims => _pendingClaims;

  List<RecentActivityItem> _recentActivity = [];
  List<RecentActivityItem> get recentActivity => _recentActivity;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  int _dataVersion = 0;
  int get dataVersion => _dataVersion;

  Future<void> initialize() async {
    _settings = await settingsService.loadSettings();
    await refreshDashboard();
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings updated) async {
    await settingsService.saveSettings(updated);
    _settings = updated;
    notifyListeners();
  }

  Future<void> refreshDashboard() async {
    _dashboardSummary = await dashboardService.getSummary();
    _pendingClaims = await dashboardService.getPendingClaims(limit: 10);
    _recentActivity = await dashboardService.getRecentActivity(limit: 12);
    _dataVersion++;
    notifyListeners();
  }

  void notifyDataChanged() {
    refreshDashboard();
  }
}
