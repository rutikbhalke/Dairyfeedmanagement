import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/app_preferences.dart';
import '../models/backup_models.dart';
import '../services/backup_codec.dart';
import '../services/google_drive_service.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

/// Dedicated Settings -> Backup & Restore screen covering Local Backup,
/// Google Drive Backup, 2-Day Automatic Backup, Restore Backup, and History.
class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool _busy = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppState>().loadBackupMetadata(force: true);
      }
    });
  }

  void _setFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _statusIsError = isError;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
  }

  String _formatBackupDate(DriveBackupFile file) {
    final match = RegExp(r'(\d{4})(\d{2})(\d{2})').firstMatch(file.name);
    if (match != null) {
      final y = int.parse(match.group(1)!);
      final m = int.parse(match.group(2)!);
      final d = int.parse(match.group(3)!);
      return DateFormat('dd MMM yyyy').format(DateTime(y, m, d));
    }
    return DateFormat('dd MMM yyyy').format(file.modifiedTime);
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _statusIsError = false;
    });
    try {
      await action();
    } on BackupException catch (e) {
      _setFeedback(e.message, isError: true);
    } catch (_) {
      _setFeedback(
        'Backup operation failed. Your app data is safe.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmRestore(BuildContext context, String label) async {
    final isMr = context.read<AppState>().language == AppLanguage.marathi;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: Theme.of(ctx).colorScheme.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(isMr ? 'रिस्टोर निश्चित करा' : 'Confirm Restore'),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Restoring this backup will replace the current application data.',
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(ctx).colorScheme.error,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              isMr
                  ? 'आधी सध्याच्या डेटाचा सेफ्टी बॅकअप आपोआप तयार केला जाईल.'
                  : 'A safety backup of current data will be created automatically before restoring.',
              style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isMr ? 'रद्द करा' : 'Cancel'),
          ),
          FilledButton(
            key: const Key('confirm_restore_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isMr ? 'रिस्टोर करा' : 'Restore'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _handleRestoreFromLocal(AppState appState) async {
    final picked = await appState.pickLocalBackupFile();
    if (picked == null || !mounted) return;
    final ok = await _confirmRestore(
      context,
      '${picked.filename} (${BackupCodec.formatBytes(picked.sizeBytes)})',
    );
    if (!ok || !mounted) return;
    await _runAction(() async {
      await appState.restoreBackupFromBytes(
        bytes: picked.bytes,
        filename: picked.filename,
        source: BackupSource.local,
      );
      _setFeedback('Backup restored successfully from ${picked.filename}.');
    });
  }

  Future<void> _handleRestoreFromDrive(AppState appState) async {
    List<DriveBackupFile>? files;
    await _runAction(() async {
      files = await appState.listDriveBackups();
    });
    if (!mounted || files == null) return;
    if (files!.isEmpty) {
      _setFeedback('No backups found in "${BackupConfig.driveFolderName}".');
      return;
    }

    final selected = await showDialog<DriveBackupFile>(
      context: context,
      builder: (ctx) => _DriveBackupsPickerDialog(
        files: files!,
        formatDate: _formatBackupDate,
      ),
    );
    if (selected == null || !mounted) return;
    final confirmed = await _confirmRestore(
      context,
      '${_formatBackupDate(selected)} • ${selected.name} (${BackupCodec.formatBytes(selected.sizeBytes)})',
    );
    if (!confirmed || !mounted) return;
    await _runAction(() async {
      await appState.restoreBackupFromDrive(selected);
      _setFeedback(
        'Backup restored successfully (${_formatBackupDate(selected)}).',
      );
    });
  }

  Future<void> _handleSwitchAccount(AppState appState) async {
    ({GoogleDriveAuthAccount account, bool accountChanged})? result;
    await _runAction(() async {
      result = await appState.switchGoogleDriveAccount();
    });
    if (!mounted || result == null) return;
    if (!result!.accountChanged) {
      _setFeedback('Connected as ${result!.account.email}.');
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Google Account Changed'),
        content: Text(
          'Now connected to ${result!.account.email}.\nKeep your current local data or restore a backup from this account?',
        ),
        actions: [
          TextButton(
            key: const Key('account_switch_keep_btn'),
            onPressed: () => Navigator.of(ctx).pop('keep'),
            child: const Text('Keep Current Data'),
          ),
          FilledButton(
            key: const Key('account_switch_restore_btn'),
            onPressed: () => Navigator.of(ctx).pop('restore'),
            child: const Text('Restore a Backup'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'restore') {
      await _handleRestoreFromDrive(appState);
    } else {
      _setFeedback(
        'Account switched to ${result!.account.email}. Current data kept.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final meta = appState.backupMetadata;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;

    return Scaffold(
      appBar: AppBar(
        title: Text(isMr ? 'बॅकअप आणि रिस्टोर' : 'Backup & Restore'),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _statusIsError
                          ? scheme.errorContainer
                          : scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _statusIsError
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_outline_rounded,
                          color: _statusIsError
                              ? scheme.onErrorContainer
                              : scheme.onSecondaryContainer,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _statusMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _statusIsError
                                  ? scheme.onErrorContainer
                                  : scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // 1. LOCAL BACKUP
                SectionHeader(title: isMr ? 'लोकल बॅकअप' : 'Local Backup'),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _MetaRow(
                          label: 'Last Local Backup Date',
                          value: _formatDateTime(meta.lastLocalBackupAt),
                        ),
                        if (meta.lastLocalBackupFilename != null) ...[
                          const SizedBox(height: 4),
                          _MetaRow(
                            label: 'File',
                            value:
                                '${meta.lastLocalBackupFilename} (${BackupCodec.formatBytes(meta.lastLocalBackupSizeBytes ?? 0)})',
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const Key('backup_create_local_btn'),
                          onPressed: _busy
                              ? null
                              : () => _runAction(() async {
                                    final file =
                                        await appState.createLocalBackup();
                                    _setFeedback(
                                      'Local backup verified: ${file.filename} (${BackupCodec.formatBytes(file.sizeBytes)}).',
                                    );
                                  }),
                          icon: const Icon(Icons.save_alt_rounded, size: 18),
                          label: const Text('Create Backup File'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                key: const Key('backup_share_local_btn'),
                                onPressed: _busy
                                    ? null
                                    : () => _runAction(() async {
                                          final res =
                                              await appState.shareLocalBackup();
                                          _setFeedback(
                                            res.shared
                                                ? 'Shared ${res.file.filename}.'
                                                : 'Backup ready: ${res.file.filename} (sharing unavailable on this device).',
                                            isError: !res.shared,
                                          );
                                        }),
                                icon: const Icon(Icons.share_rounded, size: 17),
                                label: const Text(
                                  'Share Backup File',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                key: const Key('backup_restore_local_btn'),
                                onPressed: _busy
                                    ? null
                                    : () => _handleRestoreFromLocal(appState),
                                icon: const Icon(Icons.restore_rounded, size: 17),
                                label: const Text(
                                  'Restore Backup File',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 2. GOOGLE DRIVE BACKUP
                SectionHeader(
                  title: isMr ? 'Google Drive बॅकअप' : 'Google Drive Backup',
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                BackupConfig.driveFolderName,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            StatusPill(
                              text: meta.isDriveConnected
                                  ? 'Connected'
                                  : 'Not Connected',
                              backgroundColor: meta.isDriveConnected
                                  ? scheme.secondaryContainer
                                  : scheme.surfaceContainerHighest,
                              foregroundColor: meta.isDriveConnected
                                  ? scheme.onSecondaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _MetaRow(
                          label: 'Connected Email',
                          value: meta.connectedEmail ?? '-',
                        ),
                        const SizedBox(height: 4),
                        _MetaRow(
                          label: 'Last Backup',
                          value: _formatDateTime(meta.lastDriveBackupAt),
                        ),
                        const SizedBox(height: 4),
                        _MetaRow(
                          label: 'Last Connection Test',
                          value: meta.lastConnectionTestAt == null
                              ? '-'
                              : '${_formatDateTime(meta.lastConnectionTestAt)} (${meta.lastConnectionTestOk == true ? 'OK' : 'Failed'})',
                        ),
                        const SizedBox(height: 12),
                        if (!meta.isDriveConnected)
                          FilledButton.icon(
                            key: const Key('drive_connect_btn'),
                            onPressed: _busy
                                ? null
                                : () => _runAction(() async {
                                      final acc =
                                          await appState.connectGoogleDrive();
                                      _setFeedback(
                                        'Connected to Google Drive (${acc.email}).',
                                      );
                                    }),
                            icon: const Icon(
                              Icons.add_to_drive_rounded,
                              size: 18,
                            ),
                            label: const Text('Connect Google Drive'),
                          )
                        else ...[
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  key: const Key('drive_backup_now_btn'),
                                  onPressed: _busy
                                      ? null
                                      : () => _runAction(() async {
                                            final res = await appState
                                                .backupNowToDrive();
                                            _setFeedback(
                                              res.updatedExisting
                                                  ? 'Updated today\'s Drive backup (${res.file.name}).'
                                                  : 'Uploaded Drive backup (${res.file.name}).',
                                            );
                                          }),
                                  icon: const Icon(
                                    Icons.cloud_upload_rounded,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Backup Now',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  key: const Key('drive_restore_btn'),
                                  onPressed: _busy
                                      ? null
                                      : () => _handleRestoreFromDrive(appState),
                                  icon: const Icon(
                                    Icons.cloud_download_rounded,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Restore from Drive',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const Key('drive_test_btn'),
                            onPressed: _busy
                                ? null
                                : () => _runAction(() async {
                                      final email = await appState
                                          .testGoogleDriveConnection();
                                      _setFeedback(
                                        'Drive connection OK (${email ?? meta.connectedEmail}).',
                                      );
                                    }),
                            icon: const Icon(
                              Icons.wifi_tethering_rounded,
                              size: 17,
                            ),
                            label: const Text('Test Connection'),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('drive_switch_account_btn'),
                                  onPressed: _busy
                                      ? null
                                      : () => _handleSwitchAccount(appState),
                                  child: const Text(
                                    'Change Google Account',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('drive_disconnect_btn'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: scheme.error,
                                    side: BorderSide(color: scheme.error),
                                  ),
                                  onPressed: _busy
                                      ? null
                                      : () => _runAction(() async {
                                            await appState
                                                .disconnectGoogleDrive();
                                            _setFeedback(
                                              'Disconnected Google Drive.',
                                            );
                                          }),
                                  child: const Text(
                                    'Disconnect Google Drive',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 3. AUTOMATIC BACKUP
                SectionHeader(
                  title: isMr ? 'ऑटोमॅटिक बॅकअप' : 'Automatic Backup',
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SwitchListTile(
                          key: const Key('drive_auto_backup_switch'),
                          contentPadding: EdgeInsets.zero,
                          secondary: Icon(
                            Icons.autorenew_rounded,
                            color: scheme.primary,
                          ),
                          title: const Text(
                            'Automatic Backup (Every 2 Days)',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: const Text(
                            'Schedule: 01 Jan → 03 Jan → 05 Jan → 07 Jan. Max one dated file per day; missed backups run on next app open.',
                          ),
                          value: meta.autoBackupEnabled,
                          onChanged: _busy
                              ? null
                              : (val) => _runAction(() async {
                                    await appState.setAutoBackupEnabled(val);
                                    _setFeedback(
                                      val
                                          ? 'Automatic 2-day backup enabled.'
                                          : 'Automatic backup disabled.',
                                    );
                                  }),
                        ),
                        if (meta.lastAutoBackupError != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    meta.lastAutoBackupError!,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onErrorContainer,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  key: const Key('drive_auto_retry_btn'),
                                  onPressed: _busy
                                      ? null
                                      : () => _runAction(() async {
                                            await appState.backupNowToDrive(
                                              isAuto: true,
                                            );
                                            _setFeedback(
                                              'Automatic backup retry succeeded.',
                                            );
                                          }),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 4. RESTORE BACKUP
                SectionHeader(
                  title: isMr ? 'बॅकअप रिस्टोर' : 'Restore Backup',
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Restoring this backup will replace the current application data. Every restore validates format, schema version, and all sections first, and creates a safety backup automatically.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 5. BACKUP HISTORY
                SectionHeader(
                  title: isMr ? 'बॅकअप इतिहास' : 'Backup History',
                ),
                const SizedBox(height: 8),
                if (meta.history.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'No backup history yet.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  )
                else
                  Card(
                    child: Column(
                      children: [
                        for (var i = 0; i < meta.history.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Builder(
                            builder: (_) {
                              final h = meta.history[i];
                              final icon = switch (h.source) {
                                BackupSource.local => Icons.folder_outlined,
                                BackupSource.drive =>
                                  Icons.cloud_done_outlined,
                                BackupSource.auto => Icons.autorenew_rounded,
                                BackupSource.safety =>
                                  Icons.health_and_safety_outlined,
                              };
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  icon,
                                  color: h.success
                                      ? scheme.primary
                                      : scheme.error,
                                ),
                                title: Text(
                                  h.filename,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  '${h.source.name.toUpperCase()} • ${h.action.name.toUpperCase()} • ${_formatDateTime(h.timestamp)} • ${BackupCodec.formatBytes(h.sizeBytes)}${h.errorMessage != null ? '\n${h.errorMessage}' : ''}',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: StatusPill(
                                  text: h.success ? 'OK' : 'Failed',
                                  backgroundColor: h.success
                                      ? scheme.secondaryContainer
                                      : scheme.errorContainer,
                                  foregroundColor: h.success
                                      ? scheme.onSecondaryContainer
                                      : scheme.onErrorContainer,
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
            if (_busy)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 3),
              ),
          ],
        ),
      ),
    );
  }
}

class _DriveBackupsPickerDialog extends StatelessWidget {
  const _DriveBackupsPickerDialog({
    required this.files,
    required this.formatDate,
  });

  final List<DriveBackupFile> files;
  final String Function(DriveBackupFile) formatDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AlertDialog(
      title: const Text('Select Backup Date'),
      content: SizedBox(
        width: 440,
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: files.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (ctx, i) {
            final file = files[i];
            final timeStr = DateFormat('hh:mm a').format(file.modifiedTime);
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              title: Text(
                '${formatDate(file)} • $timeStr',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${file.name} • ${BackupCodec.formatBytes(file.sizeBytes)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              trailing: FilledButton.tonal(
                key: Key('drive_backup_select_${file.id}'),
                onPressed: () => Navigator.of(ctx).pop(file),
                child: const Text('Restore'),
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
