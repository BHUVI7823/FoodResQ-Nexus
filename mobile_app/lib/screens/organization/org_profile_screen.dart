import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/organization_provider.dart';
import '../../widgets/accessible_widgets.dart';

class OrgProfileScreen extends StatefulWidget {
  final Map<String, dynamic>? existingOrg;
  const OrgProfileScreen({super.key, this.existingOrg});

  @override
  State<OrgProfileScreen> createState() => _OrgProfileScreenState();
}

class _OrgProfileScreenState extends State<OrgProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _regNoCtrl = TextEditingController();

  String _orgType = 'restaurant';
  bool _isEdit = false;

  static const _orgTypes = [
    'restaurant',
    'hotel',
    'supermarket',
    'grocery',
    'homeless_shelter',
    'ngo',
    'orphanage',
    'old_age_home',
    'community_kitchen',
  ];

  @override
  void initState() {
    super.initState();
    final org = widget.existingOrg;
    if (org != null) {
      _isEdit = true;
      _nameCtrl.text = org['name'] ?? '';
      _orgType = org['org_type'] ?? 'restaurant';
      _contactCtrl.text = org['contact_person'] ?? '';
      _emailCtrl.text = org['email'] ?? '';
      _phoneCtrl.text = org['phone'] ?? '';
      _addressCtrl.text = org['address'] ?? '';
      _stateCtrl.text = org['state'] ?? '';
      _districtCtrl.text = org['district'] ?? '';
      _pinCtrl.text = org['pin_code'] ?? '';
      _descCtrl.text = org['description'] ?? '';
      _regNoCtrl.text = org['registration_number'] ?? '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _stateCtrl.dispose();
    _districtCtrl.dispose();
    _pinCtrl.dispose();
    _descCtrl.dispose();
    _regNoCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final orgProvider = context.read<OrganizationProvider>();
    final scheme = Theme.of(context).colorScheme;

    final payload = {
      'name': _nameCtrl.text.trim(),
      'org_type': _orgType,
      'is_shelterless_focus': _orgType == 'homeless_shelter',
      'contact_person': _contactCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      'state': _stateCtrl.text.trim(),
      'district': _districtCtrl.text.trim(),
      'pin_code': _pinCtrl.text.trim(),
      'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      'registration_number': _regNoCtrl.text.trim().isEmpty ? null : _regNoCtrl.text.trim(),
    };

    try {
      if (_isEdit) {
        await orgProvider.updateOrganization(payload);
      } else {
        await orgProvider.createOrganization(payload);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: scheme.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final orgProvider = context.watch<OrganizationProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.orgProfileTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            InfoGuidanceBanner(message: l10n.orgProfileTitle),
            const SizedBox(height: 16),
            AccessibleTextField(
              controller: _nameCtrl,
              label: l10n.orgNameLabel,
              icon: Icons.business,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _orgType,
              decoration: InputDecoration(
                labelText: l10n.orgTypeLabel,
                prefixIcon: const Icon(Icons.category, size: 22),
              ),
              items: _orgTypes
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.replaceAll('_', ' ').toUpperCase())))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _orgType = v);
              },
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _contactCtrl,
              label: l10n.contactPersonLabel,
              icon: Icons.person,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _emailCtrl,
              label: l10n.emailLabel,
              icon: Icons.email,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _phoneCtrl,
              label: l10n.phoneLabel,
              icon: Icons.phone,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _addressCtrl,
              label: l10n.addressLabel,
              icon: Icons.location_on,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _stateCtrl,
              label: l10n.stateLabel,
              icon: Icons.map,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _districtCtrl,
              label: l10n.districtLabel,
              icon: Icons.location_city,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _pinCtrl,
              label: l10n.pinCodeLabel,
              icon: Icons.markunread_mailbox,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _regNoCtrl,
              label: l10n.regNumberLabel,
              icon: Icons.badge,
            ),
            const SizedBox(height: 14),
            AccessibleTextField(
              controller: _descCtrl,
              label: l10n.descriptionLabel,
              icon: Icons.description,
            ),
            const SizedBox(height: 24),
            AccessibleActionButton(
              label: l10n.saveBtn,
              icon: Icons.save,
              isLoading: orgProvider.isLoading,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
