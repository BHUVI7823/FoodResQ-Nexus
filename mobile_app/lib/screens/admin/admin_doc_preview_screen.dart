import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/admin_provider.dart';

class AdminDocPreviewScreen extends StatefulWidget {
  final int orgId;
  final int docId;
  final String docType;

  const AdminDocPreviewScreen({
    super.key,
    required this.orgId,
    required this.docId,
    required this.docType,
  });

  @override
  State<AdminDocPreviewScreen> createState() => _AdminDocPreviewScreenState();
}

class _AdminDocPreviewScreenState extends State<AdminDocPreviewScreen> {
  late Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = context
        .read<AdminProvider>()
        .fetchDocumentPreview(widget.orgId, widget.docId);
  }

  bool _isPdf(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text('${l10n.previewDocTitle}: ${widget.docType}')),
      body: FutureBuilder<Uint8List>(
        future: _bytesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text(snapshot.error.toString()));
          }
          final bytes = snapshot.data!;
          if (_isPdf(bytes)) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.picture_as_pdf, size: 84, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(
                    'PDF Verified (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            );
          }
          return InteractiveViewer(
            child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
          );
        },
      ),
    );
  }
}
