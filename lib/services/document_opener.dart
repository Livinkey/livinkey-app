// lib/services/document_opener.dart
//
// Opens one of the tenant's own documents (agreement PDF, ID scans, vehicle papers, ...).
//
// The file is downloaded through the Livinkey API (ownership is checked by the server) and
// opened from a local file. The raw storage link (Cloudinary) is NEVER opened in the browser:
// for PDFs it fails with ERR_INVALID_RESPONSE.
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api_service.dart';

class DocumentOpenResult {
  final bool ok;
  final String? message;
  const DocumentOpenResult.success() : ok = true, message = null;
  const DocumentOpenResult.failure(this.message) : ok = false;
}

class DocumentOpener {
  static String _safeName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\r\n]+'), '_').trim();
    return cleaned.isEmpty ? 'document' : cleaned;
  }

  static Future<DocumentOpenResult> open(ApiService api, Map<String, dynamic> doc) async {
    final id = doc['id'];
    if (id == null) {
      return const DocumentOpenResult.failure('This document is not available yet.');
    }

    final res = await api.downloadMyDocumentFile(id);
    if (res['success'] != true) {
      return DocumentOpenResult.failure(
        res['message']?.toString() ?? 'Could not download the document. Please try again.',
      );
    }

    final Uint8List bytes = res['bytes'] as Uint8List;
    final String filename = _safeName(res['filename']?.toString() ?? 'document_$id');

    if (kIsWeb) {
      return const DocumentOpenResult.failure('Please use the Livinkey mobile app to download documents.');
    }

    try {
      final dir = await getTemporaryDirectory();
      final folder = Directory('${dir.path}/livinkey_docs');
      if (!await folder.exists()) await folder.create(recursive: true);
      final file = File('${folder.path}/${id}_$filename');
      await file.writeAsBytes(bytes, flush: true);

      final result = await OpenFilex.open(file.path);
      if (result.type == ResultType.done) return const DocumentOpenResult.success();
      if (result.type == ResultType.noAppToOpen) {
        return const DocumentOpenResult.failure(
          'No app found to open this file. Please install a PDF viewer (for example Google Drive or Adobe Acrobat) and try again.',
        );
      }
      return DocumentOpenResult.failure(
        result.message.isNotEmpty ? result.message : 'Could not open the document.',
      );
    } catch (e) {
      debugPrint('Document open failed: $e');
      return const DocumentOpenResult.failure('Could not save or open the document on this device.');
    }
  }
}
