import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/services/download_folder.dart';
import '../../../core/widgets/widgets.dart';
import 'backup_sheet.dart';
import 'local_copies_screen.dart';
import 'restore_dialog.dart';

/// Bagian "Cadangkan & Pulihkan" di Pengaturan.
class BackupSettingsCard extends ConsumerStatefulWidget {
  const BackupSettingsCard({super.key});

  @override
  ConsumerState<BackupSettingsCard> createState() => _BackupSettingsCardState();
}

class _BackupSettingsCardState extends ConsumerState<BackupSettingsCard> {
  bool _canCopyToDownloads = false;
  bool _isEnabling = false;

  @override
  void initState() {
    super.initState();
    const DownloadFolder().isSupported.then((supported) {
      if (mounted && supported) setState(() => _canCopyToDownloads = true);
    });
  }

  Future<void> _setDownloadCopy(bool enable) async {
    if (!enable) {
      await ref.read(preferencesServiceProvider).setDownloadCopyEnabled(false);
      if (mounted) setState(() {});
      return;
    }

    setState(() => _isEnabling = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(autoBackupProvider).enableDownloadCopy();
      ref.invalidate(lastBackupProvider);
      messenger.showSnackBar(const SnackBar(
        content: Text('Salinan pertama tersimpan di '
            '${DownloadFolder.displayName}'),
      ));
    } catch (e) {
      final reason = e is PlatformException ? e.message : e;
      messenger.showSnackBar(SnackBar(
        content: Text('Folder Download tidak bisa ditulis: $reason'),
        backgroundColor: AppColors.expense,
      ));
    } finally {
      if (mounted) setState(() => _isEnabling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lastBackup = ref.watch(lastBackupProvider);

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          _tile(
            icon: Icons.cloud_upload_rounded,
            color: AppColors.brutalBlue,
            title: 'Cadangkan Data',
            subtitle: lastBackup == null
                ? 'Belum pernah dicadangkan'
                : 'Terakhir ${describeDaysAgo(lastBackup)}',
            onTap: () => showBackupSheet(context, ref),
          ),
          const Divider(height: 1),
          _tile(
            icon: Icons.cloud_download_rounded,
            color: AppColors.duitTabungan,
            title: 'Pulihkan Data',
            subtitle: 'Kembalikan data dari berkas cadangan',
            onTap: () => pickAndRestoreBackup(context),
          ),
          if (_canCopyToDownloads) ...[
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const BrutalIconBox(
                icon: Icons.folder_copy_rounded,
                color: AppColors.primary,
                size: 38,
                iconSize: 19,
              ),
              title: _title('Salin Otomatis ke Folder Download'),
              subtitle: _subtitle(
                'Tetap ada walaupun aplikasi dicopot. Aplikasi pengelola '
                'berkas di HP ini bisa membukanya.',
              ),
              value: ref.read(preferencesServiceProvider).isDownloadCopyEnabled,
              onChanged: _isEnabling ? null : _setDownloadCopy,
            ),
          ],
          const Divider(height: 1),
          _tile(
            icon: Icons.history_rounded,
            color: AppColors.duitPencapaian,
            title: 'Salinan Otomatis',
            subtitle: 'Kembali ke data beberapa hari lalu',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LocalCopiesScreen()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: BrutalIconBox(icon: icon, color: color, size: 38, iconSize: 19),
      title: _title(title),
      subtitle: _subtitle(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }

  Widget _title(String text) => Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      );

  Widget _subtitle(String text) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      text,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 12,
        color: isDark
            ? AppColors.darkTextSecondary
            : AppColors.lightTextSecondary,
      ),
    );
  }
}
