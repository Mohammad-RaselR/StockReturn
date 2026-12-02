import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_exceptions.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common_widgets.dart';
import '../../providers/app_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addrCtrl;
  late final TextEditingController _phoneCtrl;
  late String _language;
  late String _dateFormat;
  late String _themeMode;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppProvider>().settings;
    _nameCtrl = TextEditingController(text: s.businessName);
    _addrCtrl = TextEditingController(text: s.businessAddress);
    _phoneCtrl = TextEditingController(text: s.businessPhone);
    _language = s.language;
    _dateFormat = s.dateFormat;
    _themeMode = s.themeMode;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final provider = context.read<AppProvider>();
    final updated = provider.settings.copyWith(
      businessName: _nameCtrl.text.trim(),
      businessAddress: _addrCtrl.text.trim(),
      businessPhone: Validators.normalizePhone(_phoneCtrl.text),
      language: _language,
      dateFormat: _dateFormat,
      themeMode: _themeMode,
    );
    await provider.updateSettings(updated);
    if (mounted) {
      setState(() => _saving = false);
      showAppSnackBar(context, AppLocalizations.of(context).tr('save'));
    }
  }

  Future<void> _exportBackup() async {
    final provider = context.read<AppProvider>();
    try {
      final path = await provider.backupService.exportBackupToLocalFile();
      if (mounted) {
        showAppSnackBar(context, 'Backup saved: $path');
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _restoreBackup() async {
    final l10n = AppLocalizations.of(context);
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null || !mounted) return;

    final filePath = result.files.single.path!;
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.tr('restore_warning_title'),
      message: l10n.tr('restore_warning_msg'),
      confirmLabel: l10n.tr('confirm'),
    );
    if (!confirmed || !mounted) return;

    final provider = context.read<AppProvider>();
    try {
      final content = await File(filePath).readAsString();
      await provider.backupService.restoreFromJsonString(content);
      await provider.initialize();
      if (mounted) {
        final s = provider.settings;
        setState(() {
          _nameCtrl.text = s.businessName;
          _addrCtrl.text = s.businessAddress;
          _phoneCtrl.text = s.businessPhone;
          _language = s.language;
          _dateFormat = s.dateFormat;
          _themeMode = s.themeMode;
        });
        showAppSnackBar(context, 'Backup restored successfully');
      }
    } on BusinessRuleException catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          e.detail ?? l10n.tr(e.messageKey),
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('settings'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: '${l10n.tr('business_name')} *',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.tr('err_required')
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addrCtrl,
              decoration: InputDecoration(
                labelText: l10n.tr('business_address'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: l10n.tr('mobile_number'),
                hintText: '01XXXXXXXXX',
              ),
              validator: (v) =>
                  Validators.isValidBdPhone(v) ? null : l10n.tr('err_phone_bd'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('set_lang_$_language'),
              initialValue: _language,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.tr('language')),
              items: const [
                DropdownMenuItem(value: 'en', child: Text('English')),
                DropdownMenuItem(value: 'bn', child: Text('বাংলা (Bangla)')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _language = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('set_df_$_dateFormat'),
              initialValue: _dateFormat,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.tr('date_format')),
              items: AppConstants.dateFormats
                  .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _dateFormat = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('set_theme_$_themeMode'),
              initialValue: _themeMode,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.tr('theme')),
              items: [
                DropdownMenuItem(value: 'light', child: Text(l10n.tr('light'))),
                DropdownMenuItem(value: 'dark', child: Text(l10n.tr('dark'))),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _themeMode = v);
              },
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _saving ? null : _saveSettings,
              icon: const Icon(Icons.save_outlined),
              label: Text(l10n.tr('save')),
            ),
            const SizedBox(height: 24),
            SectionHeader(title: l10n.tr('backup_restore')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.download_outlined,
                      color: AppTheme.primaryNavy,
                    ),
                    title: Text(l10n.tr('export_backup')),
                    onTap: _exportBackup,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.upload_file_outlined,
                      color: AppTheme.secondaryTeal,
                    ),
                    title: Text(l10n.tr('restore_backup')),
                    onTap: _restoreBackup,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SectionHeader(title: l10n.tr('about_app')),
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('StockReturn v${AppConstants.appVersion}'),
                subtitle: Text(
                  '${l10n.tr('offline_badge')} • SQLite • ${AppConstants.currencySymbol} ${AppConstants.currencyCode}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
