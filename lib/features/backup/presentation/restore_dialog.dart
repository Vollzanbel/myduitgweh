import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/duit_type.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/services/backup_parser.dart';
import '../../../core/services/backup_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/providers.dart';

/// Meminta pengguna memilih berkas cadangan lalu memulihkannya.
/// Mengembalikan true jika data berhasil dipulihkan.
Future<bool> pickAndRestoreBackup(
  BuildContext context, {
  Future<void> Function()? onBeforeRestore,
}) {
  return readAndRestoreBackup(
    context,
    BackupService.pick,
    onBeforeRestore: onBeforeRestore,
  );
}

/// Membaca cadangan lewat [read], menampilkan isinya, lalu memulihkannya
/// setelah pengguna setuju. Berkas yang tidak sah hanya memunculkan pesan.
Future<bool> readAndRestoreBackup(
  BuildContext context,
  Future<BackupContents?> Function() read, {
  Future<void> Function()? onBeforeRestore,
}) async {
  BackupContents? contents;
  String? problem;
  try {
    contents = await read();
  } on BackupException catch (e) {
    problem = e.message;
  } catch (e) {
    problem = 'Berkas ini tidak bisa dibuka.\n\n$e';
  }
  if (!context.mounted) return false;
  await _untilUnlocked(ProviderScope.containerOf(context, listen: false));
  if (!context.mounted) return false;

  if (problem != null) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Berkas Tidak Sesuai'),
        content: Text('$problem\n\nData Anda tidak berubah.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
    return false;
  }
  if (contents == null) return false;

  final isRestored = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => RestoreDialog(contents!, onBeforeRestore: onBeforeRestore),
  );
  return isRestored ?? false;
}

/// Selama pengguna mencari berkasnya, aplikasi bisa terkunci lagi. Dialog tidak
/// boleh muncul di atas layar kunci.
Future<void> _untilUnlocked(ProviderContainer container) async {
  if (!container.read(isAppLockedProvider)) return;

  final unlocked = Completer<void>();
  final subscription = container.listen(isAppLockedProvider, (_, isLocked) {
    if (!isLocked && !unlocked.isCompleted) unlocked.complete();
  });
  await unlocked.future;
  subscription.close();
}

enum _Stage { preview, restoring, done, failed }

/// Menunjukkan isi cadangan sebelum data diganti, lalu hasilnya, supaya
/// pengguna bisa mencocokkan saldonya sendiri.
class RestoreDialog extends ConsumerStatefulWidget {
  const RestoreDialog(this.contents, {super.key, this.onBeforeRestore});

  final BackupContents contents;
  final Future<void> Function()? onBeforeRestore;

  @override
  ConsumerState<RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends ConsumerState<RestoreDialog> {
  _Stage _stage = _Stage.preview;
  String _problem = '';

  Future<void> _restore() async {
    setState(() => _stage = _Stage.restoring);
    try {
      await widget.onBeforeRestore?.call();
      await ref.read(backupServiceProvider).restore(widget.contents);
      reloadPreferenceState(ref);
      if (mounted) setState(() => _stage = _Stage.done);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _Stage.failed;
        _problem = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _stage == _Stage.restoring;
    return PopScope(
      canPop: !isBusy,
      child: AlertDialog(
        scrollable: true,
        title: Text(switch (_stage) {
          _Stage.preview || _Stage.restoring => 'Pulihkan Data Ini?',
          _Stage.done => 'Pemulihan Berhasil',
          _Stage.failed => 'Pemulihan Gagal',
        }),
        content: _stage == _Stage.failed ? Text(_problem) : _buildSummary(),
        actions: [
          if (_stage == _Stage.preview || isBusy) ...[
            TextButton(
              onPressed: isBusy ? null : () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: isBusy ? null : _restore,
              child: Text(isBusy ? 'Memulihkan...' : 'Pulihkan'),
            ),
          ] else
            ElevatedButton(
              onPressed: () => Navigator.pop(context, _stage == _Stage.done),
              child: Text(_stage == _Stage.done ? 'Selesai' : 'Tutup'),
            ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final contents = widget.contents;
    final data = contents.data;
    final createdAt = contents.createdAt;
    final version = contents.appVersion;
    final skipped = contents.skippedReasons;
    final currentCount =
        ref.watch(transactionsStreamProvider).valueOrNull?.length ?? 0;
    final backupCount = data.transactions.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (createdAt != null)
          Text(
            'Dicadangkan ${formatTanggalJam(createdAt)}'
            '${version == null ? '' : ' (versi $version)'}',
          ),
        const SizedBox(height: 10),
        Text('• $backupCount transaksi${_dateRange()}'),
        Text('• ${data.goals.length} target impian'),
        Text('• ${data.categories.length} kategori'),
        const SizedBox(height: 14),
        Text(
          _stage == _Stage.done
              ? 'Saldo sekarang. Cocokkan dengan catatan Anda:'
              : 'Saldo setelah dipulihkan:',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        for (final duit in DuitType.values.map(DuitSelection.new))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(child: Text(duit.label)),
                Expanded(
                  child: MoneyText(
                    amount: data.balanceOf(duit.ledgerKey!),
                    duit: duit,
                    alignment: Alignment.centerRight,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        if (skipped.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            '${skipped.length} baris rusak di berkas ini tidak bisa dibaca:',
            style: const TextStyle(
              color: AppColors.expense,
              fontWeight: FontWeight.w700,
            ),
          ),
          for (final reason in skipped.take(3)) Text('• $reason'),
        ],
        if (_stage == _Stage.preview && currentCount > 0) ...[
          const SizedBox(height: 14),
          if (currentCount > backupCount)
            Text(
              'Hati-hati: data di aplikasi sekarang berisi $currentCount '
              'transaksi, lebih banyak daripada cadangan ini.',
              style: const TextStyle(
                color: AppColors.expense,
                fontWeight: FontWeight.w700,
              ),
            ),
          const Text(
            'Data di aplikasi akan diganti dengan isi cadangan ini. Data yang '
            'sekarang disalin dulu ke "Salinan Otomatis".',
          ),
        ],
      ],
    );
  }

  String _dateRange() {
    final dates = [for (final t in widget.contents.data.transactions) t.date]
      ..sort();
    if (dates.isEmpty) return '';
    return ', ${formatTanggalSingkat(dates.first)} sampai '
        '${formatTanggalSingkat(dates.last)}';
  }
}
