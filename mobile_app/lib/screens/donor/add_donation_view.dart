import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

class AddDonationView extends StatefulWidget {
  final Future<bool> Function(Map<String, dynamic> donation) onSubmit;

  const AddDonationView({super.key, required this.onSubmit});

  @override
  State<AddDonationView> createState() => _AddDonationViewState();
}

class _AddDonationViewState extends State<AddDonationView> {
  final _formKey = GlobalKey<FormState>();
  final _foodNameCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _storageCtrl = TextEditingController(text: 'Refrigerated / Covered');
  final _addressCtrl = TextEditingController();
  final _pickupTimeCtrl = TextEditingController(text: 'Today, 6:00 PM - 8:00 PM');
  final _descCtrl = TextEditingController();

  String _category = 'cooked_meals';
  DateTime _preparedAt = DateTime.now().subtract(const Duration(hours: 1));
  DateTime _expiresAt = DateTime.now().add(const Duration(hours: 6));
  bool _safetyChecklistPassed = false;
  bool _submitting = false;
  String? _imageName;

  @override
  void dispose() {
    _foodNameCtrl.dispose();
    _qtyCtrl.dispose();
    _storageCtrl.dispose();
    _addressCtrl.dispose();
    _pickupTimeCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
    );
    if (res != null && res.files.isNotEmpty) {
      setState(() => _imageName = res.files.first.name);
    }
  }

  Future<bool> _submit() async {
    final scheme = Theme.of(context).colorScheme;
    if (!_formKey.currentState!.validate()) return false;
    if (!_expiresAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Expired food cannot be listed as available.'),
          backgroundColor: scheme.error,
        ),
      );
      return false;
    }
    if (!_safetyChecklistPassed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please confirm the Food Safety Checklist.'),
          backgroundColor: scheme.error,
        ),
      );
      return false;
    }

    setState(() => _submitting = true);
    try {
      final ok = await widget.onSubmit({
        'food_name': _foodNameCtrl.text.trim(),
        'category': _category,
        'quantity_kg': double.parse(_qtyCtrl.text.trim()),
        'prepared_at': _preparedAt.toUtc().toIso8601String(),
        'expires_at': _expiresAt.toUtc().toIso8601String(),
        'storage_conditions': _storageCtrl.text.trim(),
        'pickup_address': _addressCtrl.text.trim().isEmpty
            ? null
            : _addressCtrl.text.trim(),
        'pickup_window': _pickupTimeCtrl.text.trim(),
        'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        'safety_checklist_passed': true,
      });
      if (ok && mounted) {
        _foodNameCtrl.clear();
        _qtyCtrl.clear();
        _descCtrl.clear();
        setState(() {
          _safetyChecklistPassed = false;
          _imageName = null;
        });
      }
      return ok;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.volunteer_activism, color: scheme.primary, size: 28),
                        const SizedBox(width: 10),
                        const Text(
                          'Create Food Donation',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _foodNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Food Name',
                        prefixIcon: Icon(Icons.fastfood),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Food name is required' : null,
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Food Category',
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'cooked_meals', child: Text('Cooked Meals')),
                        DropdownMenuItem(value: 'bakery', child: Text('Bakery & Bread')),
                        DropdownMenuItem(value: 'produce', child: Text('Fresh Produce')),
                        DropdownMenuItem(value: 'packaged', child: Text('Packaged / Dry Goods')),
                        DropdownMenuItem(value: 'dairy', child: Text('Dairy Products')),
                      ],
                      onChanged: (v) => setState(() => _category = v ?? 'cooked_meals'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Quantity (kg)',
                        prefixIcon: Icon(Icons.scale),
                      ),
                      validator: (v) {
                        final n = double.tryParse(v ?? '');
                        if (n == null || n <= 0) return 'Enter a valid quantity (> 0 kg)';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final t = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(_preparedAt),
                              );
                              if (t != null) {
                                final now = DateTime.now();
                                setState(() => _preparedAt = DateTime(
                                      now.year,
                                      now.month,
                                      now.day,
                                      t.hour,
                                      t.minute,
                                    ));
                              }
                            },
                            icon: const Icon(Icons.schedule),
                            label: Text(
                              'Prepared: ${_preparedAt.hour}:${_preparedAt.minute.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: _expiresAt,
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(const Duration(days: 30)),
                              );
                              if (d != null && context.mounted) {
                                final t = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay.fromDateTime(_expiresAt),
                                );
                                if (t != null) {
                                  setState(() => _expiresAt = DateTime(
                                        d.year,
                                        d.month,
                                        d.day,
                                        t.hour,
                                        t.minute,
                                      ));
                                }
                              }
                            },
                            icon: const Icon(Icons.timer),
                            label: Text(
                              'Expires: ${_expiresAt.month}/${_expiresAt.day} ${_expiresAt.hour}:${_expiresAt.minute.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _storageCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Storage Conditions',
                        prefixIcon: Icon(Icons.ac_unit),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _addressCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Pickup Address',
                        prefixIcon: Icon(Icons.location_on),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _pickupTimeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Pickup Time Window',
                        prefixIcon: Icon(Icons.access_time),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description / Allergen Notes',
                        prefixIcon: Icon(Icons.notes),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.image),
                          label: const Text('Attach Food Image'),
                        ),
                        const SizedBox(width: 12),
                        if (_imageName != null)
                          Expanded(
                            child: Text(_imageName!, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      value: _safetyChecklistPassed,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Food Safety Checklist: Food is fresh, hygienically packed, and safe for consumption.',
                      ),
                      onChanged: (v) =>
                          setState(() => _safetyChecklistPassed = v ?? false),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _submitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                        ),
                        icon: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check_circle),
                        label: const Text('Submit Food Donation'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
