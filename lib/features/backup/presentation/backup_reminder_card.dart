import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/widgets/widgets.dart';
import 'backup_sheet.dart';

/// Pengingat di Beranda jika data belum punya cadangan yang baru.
class BackupReminderCard extends ConsumerWidget {
  const BackupReminderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isBackupDueProvider)) return const SizedBox.shrink();
    final lastBackup = ref.watch(lastBackupProvider);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const BrutalIconBox(
                  icon: Icons.shield_outlined,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    lastBackup == null
                        ? 'Data Anda belum pernah dicadangkan. Jika HP rusak '
                            'atau aplikasi dicopot, datanya ikut hilang.'
                        : 'Cadangan terakhir ${describeDaysAgo(lastBackup)}. '
                            'Buat yang baru supaya catatan terbaru ikut aman.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(preferencesServiceProvider)
                        .setBackupReminderAfter(
                          DateTime.now().add(const Duration(days: 3)),
                        );
                    ref.invalidate(isBackupDueProvider);
                  },
                  child: const Text('Nanti'),
                ),
                TextButton(
                  onPressed: () => showBackupSheet(context, ref),
                  child: const Text('Cadangkan Sekarang'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
