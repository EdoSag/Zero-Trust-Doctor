import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum ReportFormat {
  html('html', 'text/html'),
  json('json', 'application/json');

  const ReportFormat(this.extension, this.mimeType);

  final String extension;
  final String mimeType;
}

/// Where a saved report went: a file on a computer, the share sheet on a
/// phone.
class SavedReport {
  const SavedReport.file(String this.path) : shared = false;
  const SavedReport.shared() : path = null, shared = true;

  final String? path;
  final bool shared;
}

/// Hands a report to the user. Tests give their own.
abstract interface class ReportSaver {
  Future<SavedReport> save({
    required String name,
    required String content,
    required ReportFormat format,
  });

  /// Opens a saved file with the system's own program for it.
  Future<void> open(String path);
}

/// `zt-doctor-report-20261128-2100`, from the time of the check.
String reportFileName(DateTime readAt) {
  String two(int n) => n.toString().padLeft(2, '0');
  final t = readAt.toLocal();
  return 'zt-doctor-report-${t.year}${two(t.month)}${two(t.day)}-'
      '${two(t.hour)}${two(t.minute)}';
}

class DeviceReportSaver implements ReportSaver {
  const DeviceReportSaver();

  @override
  Future<SavedReport> save({
    required String name,
    required String content,
    required ReportFormat format,
  }) async {
    final fileName = '$name.${format.extension}';
    if (Platform.isAndroid || Platform.isIOS) {
      // A phone has no "Downloads" an app may write to freely: the file
      // goes to the app's own temporary folder and from there to wherever
      // the user sends it.
      final folder = await getTemporaryDirectory();
      final file = File('${folder.path}/$fileName');
      await file.writeAsString(content, encoding: utf8);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: format.mimeType)]),
      );
      return const SavedReport.shared();
    }
    final folder =
        await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final file = File('${folder.path}${Platform.pathSeparator}$fileName');
    await file.writeAsString(content, encoding: utf8);
    return SavedReport.file(file.path);
  }

  @override
  Future<void> open(String path) => launchUrl(Uri.file(path));
}

final reportSaverProvider = Provider<ReportSaver>(
  (ref) => const DeviceReportSaver(),
);
