import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:stock_return_bd/app.dart';
import 'package:stock_return_bd/core/database/database_helper.dart';
import 'package:stock_return_bd/features/products/products_screen.dart';
import 'package:stock_return_bd/providers/app_provider.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('stock_return_bd_widget_');
    final dbPath = p.join(tempDir.path, 'widget_test.db');
    await DatabaseHelper.instance.resetConnection();
    DatabaseHelper.instance.configureForTesting(dbPath: dbPath);
  });

  tearDown(() async {
    await DatabaseHelper.instance.resetConnection();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
    'StockReturnBdApp renders Dashboard, navigates Total Products, switches Bangla, and adapts layout',
    (WidgetTester tester) async {
      late AppProvider provider;
      await tester.runAsync(() async {
        provider = AppProvider();
        await provider.initialize();
      });

      // Test narrow phone viewport (320x640) for overflow safety
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: const StockReturnBdApp(),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      // Verify English bottom nav & dashboard labels
      expect(find.text('StockReturn'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Purchases'), findsOneWidget);
      expect(find.text('Returns'), findsOneWidget);
      expect(find.text('Suppliers'), findsOneWidget);
      expect(find.text('More'), findsOneWidget);
      expect(find.text('Total Products'), findsOneWidget);

      // Tap Total Products card -> opens ProductsScreen
      await tester.tap(find.text('Total Products'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(find.byType(ProductsScreen), findsOneWidget);

      // Pop back to Dashboard
      Navigator.of(tester.element(find.byType(ProductsScreen))).pop();
      await tester.pump();
      await tester.pump();

      // Switch to wide tablet viewport (900x800) -> NavigationRail should appear
      tester.view.physicalSize = const Size(900, 800);
      await tester.pump();
      expect(find.byType(NavigationRail), findsOneWidget);

      // Switch language to Bangla via AppProvider and verify instant localization
      await tester.runAsync(() async {
        await provider.updateSettings(
          provider.settings.copyWith(language: 'bn'),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump();

      expect(find.text('ড্যাশবোর্ড'), findsOneWidget);
      expect(find.text('ক্রয়'), findsOneWidget);
      expect(find.text('ফেরত'), findsOneWidget);
      expect(find.text('সরবরাহকারী'), findsOneWidget);
      expect(find.text('আরও'), findsOneWidget);

      // Navigate to More tab
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pump();
      await tester.pump();
      expect(find.text('পণ্য'), findsOneWidget);
      expect(find.text('মজুত'), findsOneWidget);
      expect(find.text('রিপোর্ট'), findsOneWidget);
    },
  );
}
