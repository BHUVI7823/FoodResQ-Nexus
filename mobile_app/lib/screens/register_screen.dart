import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../widgets/accessible_widgets.dart';
import '../widgets/modern_ui.dart';
import 'otp_screen.dart';
import 'settings_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _orgNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  final Set<String> _selectedRoles = {'donor'};
  String _orgType = 'restaurant';
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _orgNameCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  void _toggleRole(String role) {
    setState(() {
      if (_selectedRoles.contains(role)) {
        if (_selectedRoles.length > 1) _selectedRoles.remove(role);
      } else {
        _selectedRoles.add(role);
      }
      if (_selectedRoles.contains('donor')) {
        _orgType = 'restaurant';
      } else if (_selectedRoles.contains('recipient')) {
        _orgType = 'homeless_shelter';
      }
    });
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;

    try {
      await auth.register(
        fullName: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        password: _passwordCtrl.text,
        roles: _selectedRoles.toList(),
      );
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => OtpScreen(email: _emailCtrl.text.trim())),
        );
      }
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
    final auth = context.watch<AuthProvider>();
    final needsOrg =
        _selectedRoles.contains('donor') || _selectedRoles.contains('recipient');

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.registerTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.settingsTitle,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(26),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(child: BrandLogoMark(size: 48)),
                      const SizedBox(height: 12),
                      const Center(
                        child: Text(
                          'Create Your Account',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const InfoGuidanceBanner(
                        message: 'Select one or more roles (e.g. Donor + Volunteer) on one verified account.',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(labelText: l10n.fullNameLabel, prefixIcon: const Icon(Icons.person_outline)),
                        validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(labelText: l10n.emailLabel, prefixIcon: const Icon(Icons.email_outlined)),
                        validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(labelText: l10n.phoneLabel, prefixIcon: const Icon(Icons.phone_outlined)),
                        validator: (v) => (v == null || v.trim().length < 7) ? 'Enter a valid phone number' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: l10n.passwordLabel,
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: (v) => (v == null || v.length < 8) ? 'Minimum 8 characters required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _confirmPasswordCtrl,
                        obscureText: _obscurePassword,
                        decoration: const InputDecoration(labelText: 'Confirm Password', prefixIcon: Icon(Icons.lock_reset)),
                        validator: (v) => v != _passwordCtrl.text ? 'Passwords do not match' : null,
                      ),
                      const SizedBox(height: 18),
                      Text(l10n.selectRole, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _RoleChip(label: l10n.roleDonor, icon: Icons.storefront, selected: _selectedRoles.contains('donor'), onTap: () => _toggleRole('donor')),
                          const SizedBox(width: 8),
                          _RoleChip(label: l10n.roleRecipient, icon: Icons.home_work, selected: _selectedRoles.contains('recipient'), onTap: () => _toggleRole('recipient')),
                          const SizedBox(width: 8),
                          _RoleChip(label: l10n.roleVolunteer, icon: Icons.delivery_dining, selected: _selectedRoles.contains('volunteer'), onTap: () => _toggleRole('volunteer')),
                        ],
                      ),
                      if (needsOrg) ...[
                        const SizedBox(height: 16),
                        TextFormField(controller: _orgNameCtrl, decoration: InputDecoration(labelText: l10n.orgNameLabel, prefixIcon: const Icon(Icons.business))),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _orgType,
                          decoration: InputDecoration(labelText: l10n.orgTypeLabel, prefixIcon: const Icon(Icons.category)),
                          items: const [
                            DropdownMenuItem(value: 'restaurant', child: Text('Restaurant')),
                            DropdownMenuItem(value: 'hotel', child: Text('Hotel')),
                            DropdownMenuItem(value: 'supermarket', child: Text('Supermarket')),
                            DropdownMenuItem(value: 'homeless_shelter', child: Text('Homeless Shelter')),
                            DropdownMenuItem(value: 'ngo', child: Text('NGO')),
                            DropdownMenuItem(value: 'community_kitchen', child: Text('Community Kitchen')),
                          ],
                          onChanged: (v) { if (v != null) setState(() => _orgType = v); },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(controller: _addressCtrl, decoration: InputDecoration(labelText: l10n.addressLabel, prefixIcon: const Icon(Icons.location_on))),
                      ],
                      const SizedBox(height: 22),
                      AccessibleActionButton(label: l10n.registerBtn, icon: Icons.person_add, isLoading: auth.isLoading, onPressed: _handleRegister),
                      const SizedBox(height: 10),
                      Center(child: TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.haveAccount))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleChip({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? (isDark ? scheme.primary.withValues(alpha: 0.2) : const Color(0xFFE5F5ED))
                : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary : Theme.of(context).dividerColor,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 26, color: selected ? scheme.primary : scheme.onSurfaceVariant),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
