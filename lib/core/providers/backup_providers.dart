import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/repositories/providers.dart';
import '../services/auto_backup.dart';
import '../services/backup_service.dart';
import '../services/incoming_backup.dart';
import '../services/local_copies.dart';
import 'app_state_provider.dart';

final localCopiesProvider = Provider<LocalCopies>(
  (ref) => LocalCopies(getApplicationDocumentsDirectory),
);

final incomingBackupProvider = Provider<IncomingBackup>(
  (ref) => IncomingBackup(getTemporaryDirectory),
);

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(
    db: ref.watch(appDatabaseProvider),
    prefs: ref.watch(preferencesServiceProvider),
    copies: ref.watch(localCopiesProvider),
  );
});

final autoBackupProvider = Provider<AutoBackup>((ref) {
  return AutoBackup(
    backup: ref.watch(backupServiceProvider),
    copies: ref.watch(localCopiesProvider),
    prefs: ref.watch(preferencesServiceProvider),
  );
});

/// Kapan data terakhir tersimpan di luar aplikasi. Muat ulang dengan
/// `ref.invalidate` setelah membuat cadangan.
final lastBackupProvider = Provider<DateTime?>(
  (ref) => ref.watch(preferencesServiceProvider).lastBackupAt,
);

/// True jika sudah waktunya mengingatkan pengguna untuk mencadangkan data.
final isBackupDueProvider = Provider<bool>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).valueOrNull ?? [];
  // Pengguna baru tidak perlu langsung diingatkan
  if (transactions.length < 5) return false;

  final now = DateTime.now();
  final snoozedUntil =
      ref.watch(preferencesServiceProvider).backupReminderAfter;
  if (snoozedUntil != null && now.isBefore(snoozedUntil)) return false;

  final lastBackup = ref.watch(lastBackupProvider);
  return lastBackup == null || now.difference(lastBackup).inDays >= 7;
});

String describeDaysAgo(DateTime date) {
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(date.year, date.month, date.day))
      .inDays;
  return switch (days) {
    <= 0 => 'hari ini',
    1 => 'kemarin',
    _ => '$days hari lalu',
  };
}

/// Memuat ulang nama dan pilihan tampilan setelah isinya diganti oleh pemulihan
/// atau reset. Data keuangan tidak perlu karena layarnya memantau database.
void reloadPreferenceState(WidgetRef ref) {
  ref.invalidate(userNameProvider);
  ref.invalidate(themeModeProvider);
  ref.invalidate(historyFilterProvider);
  ref.invalidate(activeDuitProvider);
  ref.invalidate(duitHideBalanceProvider);
  ref.invalidate(hideBalanceProvider);
}
