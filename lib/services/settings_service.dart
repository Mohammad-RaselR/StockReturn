import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../models/ledger_and_dashboard.dart';

class SettingsService {
  SettingsService({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<AppSettings> loadSettings() async {
    final db = await _dbHelper.database;
    final rows = await db.query('settings');
    final map = <String, String>{
      for (final r in rows) r['key'] as String: r['value'] as String,
    };

    // Simple preferences fallback in SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      map['language'] ??= prefs.getString('language') ?? 'en';
      map['theme_mode'] ??= prefs.getString('theme_mode') ?? 'light';
    } catch (_) {
      // Ignore in non-plugin test environments
    }

    return AppSettings(
      businessName: map['business_name'] ?? 'StockReturn Shop',
      businessAddress: map['business_address'] ?? 'Dhaka, Bangladesh',
      businessPhone: map['business_phone'] ?? '',
      currency: map['currency'] ?? AppConstants.currencyCode,
      language: map['language'] ?? 'en',
      dateFormat: map['date_format'] ?? AppConstants.dateFormatDMY,
      themeMode: map['theme_mode'] ?? 'light',
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();
    final pairs = {
      'business_name': settings.businessName,
      'business_address': settings.businessAddress,
      'business_phone': settings.businessPhone,
      'currency': settings.currency,
      'language': settings.language,
      'date_format': settings.dateFormat,
      'theme_mode': settings.themeMode,
    };

    await db.transaction((txn) async {
      for (final entry in pairs.entries) {
        await txn.rawInsert(
          '''
          INSERT INTO settings(key, value, updated_at)
          VALUES(?, ?, ?)
          ON CONFLICT(key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at
        ''',
          [entry.key, entry.value, now],
        );
      }
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('language', settings.language);
      await prefs.setString('theme_mode', settings.themeMode);
    } catch (_) {}
  }
}
