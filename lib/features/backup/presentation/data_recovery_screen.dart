import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/services/backup_parser.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/providers.dart';
import 'local_copies_screen.dart';
import 'restore_dialog.dart';

/// Tampil jika database tidak bisa dibuka, supaya pengguna selalu punya jalan
/// keluar. Tidak ada pilihan di sini yang menghapus data lama.
class DataRecoveryScreen extends ConsumerWidget {
  const DataRecoveryScreen({super.key});

  /// Database yang gagal dibuka tidak bisa dicoba ulang, jadi dibuat yang baru.
  void _reopen(BuildContext context, WidgetRef ref) {
    ref.invalidate(appDatabaseProvider);
    context.go('/');
  }

  Future<void> _setBrokenDatabaseAside(WidgetRef ref) async {
    // Berkas database hanya boleh dipindah setelah tidak dipakai lagi
    try {
      await ref
          .read(appDatabaseProvider)
          .close()
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const BackupException(
        'Data masih diproses. Tutup aplikasi ini, buka lagi, lalu ulangi.',
      );
    } catch (_) {
      // Database yang tidak pernah terbuka tidak perlu ditutup
    }
    await ref.read(localCopiesProvider).setDatabaseAside();
    ref.invalidate(appDatabaseProvider);
  }

  /// Menjalankan [action]. Jika gagal, pesannya ditampilkan ke pengguna.
  Future<bool> _attempt(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      return true;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Belum berhasil. $e')));
      return false;
    }
  }

  Future<void> _startEmpty(BuildContext context, WidgetRef ref) async {
    final isSure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mulai dengan Data Kosong?'),
        content: const Text(
          'Data yang bermasalah tidak dihapus. Berkasnya disimpan di '
          'Pengaturan > Salinan Otomatis, jadi masih bisa dikirim untuk '
          'diperbaiki.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Mulai Kosong'),
          ),
        ],
      ),
    );
    if (isSure != true || !context.mounted) return;
    final isMoved =
        await _attempt(context, () => _setBrokenDatabaseAside(ref));
    if (isMoved && context.mounted) context.go('/');
  }

  Future<void> _shareDatabase(WidgetRef ref) async => BackupService.shareRawFile(
      await ref.read(localCopiesProvider).databaseFile());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DotGridBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerLeft,
                child: BrutalIconBox(
                  icon: Icons.healing_rounded,
                  color: AppColors.primary,
                  size: 64,
                  iconSize: 32,
                  withShadow: true,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Data belum bisa dibuka',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Catatan Anda tidak dihapus dan masih tersimpan di HP ini. '
                'Coba buka lagi dulu. Jika tetap gagal, pulihkan dari salinan '
                'atau berkas cadangan.',
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                text: 'Coba Lagi',
                icon: Icons.refresh_rounded,
                onPressed: () => _reopen(context, ref),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                text: 'Pulihkan dari Salinan Otomatis',
                icon: Icons.history_rounded,
                backgroundColor: AppColors.duitTabungan,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LocalCopiesScreen(
                      onBeforeRestore: () => _setBrokenDatabaseAside(ref),
                      onRestored: () => context.go('/'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                text: 'Pulihkan dari Berkas Cadangan',
                icon: Icons.folder_open_rounded,
                backgroundColor: AppColors.brutalBlue,
                onPressed: () async {
                  final isRestored = await pickAndRestoreBackup(
                    context,
                    onBeforeRestore: () => _setBrokenDatabaseAside(ref),
                  );
                  if (isRestored && context.mounted) context.go('/');
                },
              ),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () => _attempt(context, () => _shareDatabase(ref)),
                child: const Text('Kirim berkas data untuk diperbaiki'),
              ),
              TextButton(
                onPressed: () => _startEmpty(context, ref),
                child: const Text('Mulai dengan data kosong'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
