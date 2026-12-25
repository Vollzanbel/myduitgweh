import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/widgets/widgets.dart';

/// Pilihan tempat menyimpan cadangan, lalu membuatnya.
Future<void> showBackupSheet(BuildContext context, WidgetRef ref) async {
  final save = await showModalBottomSheet<Future<bool> Function(BackupService)>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BrutalSectionHeader(
              title: 'Cadangkan Data',
              subtitle: 'Satu berkas berisi seluruh data Anda. Simpan di luar '
                  'aplikasi supaya tidak ikut hilang.',
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const BrutalIconBox(
                icon: Icons.save_alt_rounded,
                color: AppColors.primary,
              ),
              title: const Text('Simpan ke HP'),
              subtitle: const Text('Pilih folder, misalnya Download'),
              onTap: () =>
                  Navigator.pop(ctx, (BackupService b) => b.saveToPhone()),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const BrutalIconBox(
                icon: Icons.share_rounded,
                color: AppColors.brutalBlue,
                iconColor: Colors.white,
              ),
              title: const Text('Kirim ke Aplikasi Lain'),
              subtitle: const Text(
                'Penyimpanan online, chat, atau email. Paling aman jika HP '
                'hilang.',
              ),
              onTap: () => Navigator.pop(ctx, (BackupService b) => b.share()),
            ),
          ],
        ),
      ),
    ),
  );
  if (save == null || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  try {
    final isSaved = await save(ref.read(backupServiceProvider));
    if (isSaved) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Cadangan berhasil dibuat')),
      );
    }
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('Cadangan gagal dibuat: $e'),
        backgroundColor: AppColors.expense,
      ),
    );
  }
  ref.invalidate(lastBackupProvider);
}
