import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/supplier.dart';
import '../../providers/app_provider.dart';

class SupplierFormScreen extends StatefulWidget {
  const SupplierFormScreen({super.key, this.existing});

  final Supplier? existing;

  @override
  State<SupplierFormScreen> createState() => _SupplierFormScreenState();
}

class _SupplierFormScreenState extends State<SupplierFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _companyCtrl;
  late final TextEditingController _repCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _altPhoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _upazilaCtrl;
  late final TextEditingController _marketCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _notesCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _companyCtrl = TextEditingController(text: e?.companyName ?? '');
    _repCtrl = TextEditingController(text: e?.representativeName ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _altPhoneCtrl = TextEditingController(text: e?.altPhone ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _districtCtrl = TextEditingController(text: e?.district ?? '');
    _upazilaCtrl = TextEditingController(text: e?.upazila ?? '');
    _marketCtrl = TextEditingController(text: e?.marketLocation ?? '');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _companyCtrl.dispose();
    _repCtrl.dispose();
    _phoneCtrl.dispose();
    _altPhoneCtrl.dispose();
    _addressCtrl.dispose();
    _districtCtrl.dispose();
    _upazilaCtrl.dispose();
    _marketCtrl.dispose();
    _emailCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final provider = context.read<AppProvider>();
    final now = DateTime.now().toIso8601String();
    final e = widget.existing;

    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();

    final supplier = Supplier(
      id: e?.id,
      supplierCode: e?.supplierCode ?? '',
      name: _nameCtrl.text.trim(),
      companyName: opt(_companyCtrl),
      representativeName: opt(_repCtrl),
      phone: opt(_phoneCtrl) != null
          ? Validators.normalizePhone(_phoneCtrl.text)
          : null,
      altPhone: opt(_altPhoneCtrl) != null
          ? Validators.normalizePhone(_altPhoneCtrl.text)
          : null,
      address: opt(_addressCtrl),
      district: opt(_districtCtrl),
      upazila: opt(_upazilaCtrl),
      marketLocation: opt(_marketCtrl),
      email: opt(_emailCtrl),
      notes: opt(_notesCtrl),
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      if (e == null) {
        await provider.supplierService.createSupplier(supplier);
      } else {
        await provider.supplierService.updateSupplier(supplier);
      }
      provider.notifyDataChanged();
      if (mounted) Navigator.pop(context, true);
    } catch (err) {
      if (mounted) {
        showAppSnackBar(context, err.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEdit ? l10n.tr('edit_supplier') : l10n.tr('add_supplier'),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: '${l10n.tr('supplier_name')} *',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.tr('err_required')
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _companyCtrl,
              decoration: InputDecoration(labelText: l10n.tr('company_name')),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _repCtrl,
              decoration: InputDecoration(
                labelText: l10n.tr('representative_name'),
              ),
            ),
            const SizedBox(height: 12),
            AdaptiveFieldRow(
              first: TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: l10n.tr('mobile_number'),
                  hintText: '01XXXXXXXXX',
                ),
                validator: (v) => Validators.isValidBdPhone(v)
                    ? null
                    : l10n.tr('err_phone_bd'),
              ),
              second: TextFormField(
                controller: _altPhoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: l10n.tr('alt_phone'),
                  hintText: '+8801XXXXXXXXX',
                ),
                validator: (v) => Validators.isValidBdPhone(v)
                    ? null
                    : l10n.tr('err_phone_bd'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addressCtrl,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.tr('address')),
            ),
            const SizedBox(height: 12),
            AdaptiveFieldRow(
              first: TextFormField(
                controller: _districtCtrl,
                decoration: InputDecoration(labelText: l10n.tr('district')),
              ),
              second: TextFormField(
                controller: _upazilaCtrl,
                decoration: InputDecoration(labelText: l10n.tr('upazila')),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _marketCtrl,
              decoration: InputDecoration(
                labelText: l10n.tr('market_location'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: l10n.tr('email')),
              validator: (v) =>
                  Validators.isValidEmail(v) ? null : l10n.tr('err_email'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.tr('notes')),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );
  }
}
