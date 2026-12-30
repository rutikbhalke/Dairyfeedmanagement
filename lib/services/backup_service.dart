import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/tenant_models.dart';
import 'backup_codec.dart';
import 'backup_file_helper.dart';

class BackupService {
  static String buildBackupFilename(DairyTenant tenant, DateTime now) {
    return BackupCodec.buildLocalFilename(now);
  }

  static Future<bool> saveOrShareBackup({
    required DairyTenant tenant,
    required String jsonContent,
    required DateTime now,
  }) async {
    final filename = buildBackupFilename(tenant, now);
    final exported = await exportBackupFile(
      jsonContent: jsonContent,
      filename: filename,
      title: 'DairyBook Backup - ${tenant.name}',
    );
    if (!exported) {
      await Clipboard.setData(ClipboardData(text: jsonContent));
    }
    return exported;
  }

  static Future<bool> openGoogleDrive() async {
    final uri = Uri.parse('https://drive.google.com/drive/u/0/my-drive');
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
