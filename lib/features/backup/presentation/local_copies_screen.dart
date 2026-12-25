import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/backup_providers.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/services/local_copies.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import 'restore_dialog.dart';

/// Daftar salinan yang dibuat aplikasi sendiri, untuk dipulihkan atau dikirim.
class LocalCopiesScreen extends ConsumerStatefulWidget {
  const LocalCopiesScreen({super.key, this.onBeforeRestore, this.onRestored});

  /// Dijalankan setelah pengguna setuju dan sebelum data diganti.
  final Future<void> Function()? onBeforeRestore;
  final VoidCallback? onRestored;

  @override
  ConsumerState<LocalCopiesScreen> createState() => _LocalCopiesScreenState();
}

class _LocalCopiesScreenState extends ConsumerState<LocalCopiesScreen> {
  late Future<List<LocalCopy>> _copies = ref.read(localCopiesProvider).list();

  void _reload() {
    setState(() {
      _copies = ref.read(localCopiesProvider).list();
    });
  }

  Future<void> _restore(LocalCopy copy) async {
    final isRestored = await readAndRestoreBackup(
      context,
      () async => BackupService.read(await copy.file.readAsBytes()),
      onBeforeRestore: widget.onBeforeRestore,
    );
    if (!isRestored || !mounted) return;
    _reload();
    widget.onRestored?.call();
  }

  @override
  Widget build(BuildContext context) {
    return DotGridBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Salinan Otomatis')),
        body: FutureBuilder(
          future: _copies,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorState(
                message: 'Daftar salinan tidak bisa dibuka: ${snapshot.error}',
                onRetry: _reload,
              );
            }
            final copies = snapshot.data;
            if (copies == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (copies.isEmpty) {
              return const EmptyState(
                title: 'Belum Ada Salinan',
                message: 'Salinan pertama dibuat sendiri setelah Anda mencatat '
                    'transaksi.',
                icon: Icons.history_rounded,
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Aplikasi menyalin data Anda sendiri setiap hari selama ada '
                  'perubahan. Salinan ini ikut hilang jika aplikasi dicopot, '
                  'jadi tetap buat cadangan di luar aplikasi.',
                ),
                const SizedBox(height: 16),
                for (final copy in copies) _buildCopy(copy),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCopy(LocalCopy copy) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatTanggalJam(copy.savedAt),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(copy.kind.label),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => BackupService.shareRawFile(copy.file),
                child: const Text('Bagikan'),
              ),
              TextButton(
                onPressed: () => _restore(copy),
                child: const Text('Lihat & Pulihkan'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
