import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/organization_provider.dart';
import '../../widgets/accessible_widgets.dart';
import '../../widgets/modern_ui.dart';

class OrgDocumentsScreen extends StatefulWidget {
  const OrgDocumentsScreen({super.key});

  @override
  State<OrgDocumentsScreen> createState() => _OrgDocumentsScreenState();
}

class _OrgDocumentsScreenState extends State<OrgDocumentsScreen> {
  String _docType = 'registration_certificate';
  List<int>? _selectedBytes;
  String? _selectedName;

  static const _docTypes = [
    'registration_certificate',
    'government_proof',
    'supporting_document',
  ];

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (result != null && result.files.isNotEmpty) {
      final file = result.files.first;
      if (file.bytes != null) {
        setState(() {
          _selectedBytes = file.bytes!;
          _selectedName = file.name;
        });
      }
    }
  }

  Future<void> _upload() async {
    if (_selectedBytes == null || _selectedName == null) return;
    final orgProvider = context.read<OrganizationProvider>();

    try {
      await orgProvider.uploadDocument(
        documentType: _docType,
        fileBytes: _selectedBytes!,
        filename: _selectedName!,
      );
      setState(() {
        _selectedBytes = null;
        _selectedName = null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final orgProvider = context.watch<OrganizationProvider>();
    final docs = (orgProvider.organization?['documents'] as List<dynamic>?) ?? [];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.orgDocsTitle)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InfoGuidanceBanner(message: l10n.orgDocsTitle),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _docType,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                prefixIcon: const Icon(Icons.description),
              ),
              items: _docTypes
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.replaceAll('_', ' ').toUpperCase())))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _docType = v);
              },
            ),
            const SizedBox(height: 14),
            AccessibleActionButton(
              label: _selectedName ?? l10n.chooseFileBtn,
              icon: Icons.attach_file,
              backgroundColor: Theme.of(context).colorScheme.secondary,
              onPressed: _pickFile,
            ),
            const SizedBox(height: 14),
            AccessibleActionButton(
              label: l10n.uploadDocBtn,
              icon: Icons.cloud_upload,
              isLoading: orgProvider.isLoading,
              onPressed: _selectedBytes == null ? null : _upload,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                itemCount: docs.length,
                itemBuilder: (_, i) {
                  final d = docs[i] as Map<String, dynamic>;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(Icons.insert_drive_file, color: Theme.of(context).colorScheme.primary),
                      title: Text(d['document_type'] ?? ''),
                      trailing: StatusBadge(status: (d['status'] ?? 'pending').toString()),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
