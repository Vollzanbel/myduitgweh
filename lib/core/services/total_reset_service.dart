import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/providers.dart';
import '../providers/app_state_provider.dart';
import '../providers/backup_providers.dart';

class TotalResetService {
  TotalResetService._();

  /// Mengembalikan aplikasi seperti baru dipasang: data keuangan, salinan
  /// internal, pengaturan, serta PIN dan pertanyaan pemulihannya.
  ///
  /// Salinan internal ikut dihapus karena reset ini juga bisa dilakukan dari
  /// layar "Lupa PIN"; tanpa itu isinya bisa dibuka tanpa PIN. Berkas cadangan
  /// yang disimpan di luar aplikasi tidak disentuh.
  static Future<void> performTotalReset(WidgetRef ref) async {
    final copies = ref.read(localCopiesProvider);
    try {
      await ref.read(appDatabaseProvider).resetAll();
    } catch (_) {
      // Database tidak bisa dibuka: singkirkan supaya dibuat ulang dari awal
      ref.invalidate(appDatabaseProvider);
      await copies.setDatabaseAside();
    }
    await copies.deleteAll();
    await ref.read(securityServiceProvider).wipeAllSecurityData();
    await ref.read(preferencesServiceProvider).clearAll();
    reloadPreferenceState(ref);
    ref.invalidate(isPinEnabledProvider);
    ref.invalidate(isAppLockedProvider);
  }
}
