import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/about_text.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/services/total_reset_service.dart';
import '../../../core/widgets/verify_pin_sheet.dart';
import '../../../core/widgets/widgets.dart';
import '../../backup/presentation/backup_settings_card.dart';
import '../../security/presentation/create_pin_screen.dart';
import '../../security/presentation/recovery_questions_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // Dialog Ubah Nama
  Future<void> _showChangeNameDialog(String currentName) async {
    final nameCtrl = TextEditingController(text: currentName);
    String? errorText;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Ubah Nama Panggilan',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nama ini akan ditampilkan pada sapaan Beranda dan judul tabungan Anda.',
                  style: GoogleFonts.plusJakartaSans(fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: 'Nama panggilan',
                    errorText: errorText,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.darkAccent,
                ),
                onPressed: () async {
                  final newName = nameCtrl.text.trim();
                  if (newName.length < 2) {
                    setModalState(() {
                      errorText = 'Nama minimal 2 karakter ya';
                    });
                    return;
                  }
                  if (newName.length > 20) {
                    setModalState(() {
                      errorText = 'Nama maksimal 20 karakter ya';
                    });
                    return;
                  }

                  await ref.read(userNameProvider.notifier).updateName(newName);
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Nama berhasil diubah menjadi "$newName"'),
                        backgroundColor: AppColors.darkAccent,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  // Dialog Reset Semua Data (2 Langkah dengan ketik "HAPUS")
  Future<void> _handleResetAllData() async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.expense),
            const SizedBox(width: 8),
            Text(
              'Reset Semua Data?',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Text(
          'SEMUA DATA AKAN HILANG PERMANEN DAN TIDAK BISA DIKEMBALIKAN:\n\n'
          '• Seluruh transaksi dan riwayat mutasi\n'
          '• Saldo, tabungan, dan target impian\n'
          '• Salinan Otomatis di dalam aplikasi\n'
          '• PIN keamanan dan pertanyaan pemulihan\n\n'
          'Berkas cadangan yang sudah Anda simpan di luar aplikasi tidak ikut '
          'terhapus.',
          style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );

    if (step1 != true || !mounted) return;

    final confirmCtrl = TextEditingController();
    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isMatch = confirmCtrl.text.trim() == 'HAPUS';
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Ketik "HAPUS" untuk Konfirmasi',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w800,
                color: AppColors.expense,
                fontSize: 16,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Untuk memastikan Anda benar-benar yakin ingin menghapus seluruh data aplikasi, ketik kata HAPUS di bawah:',
                  style: GoogleFonts.plusJakartaSans(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'Ketik HAPUS',
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.expense,
                  foregroundColor: Colors.white,
                ),
                onPressed: isMatch ? () => Navigator.pop(ctx, true) : null,
                child: const Text('HAPUS SEMUA DATA'),
              ),
            ],
          );
        },
      ),
    );

    if (step2 == true && mounted) {
      await TotalResetService.performTotalReset(ref);
      if (mounted) {
        context.go('/panduan');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userName = ref.watch(userNameProvider);
    final isPinEnabled = ref.watch(isPinEnabledProvider);

    return DotGridBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          'Pengaturan',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
        children: [
          // Section 1: Profil
          _buildSectionHeader('Profil Pengguna'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.all(16),
            onTap: () => _showChangeNameDialog(userName),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: AppColors.primary,
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkStrongBorder
                          : AppColors.inkBlack,
                      width: 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.shadowFor(isDark),
                        offset: const Offset(2, 2),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: userName.isNotEmpty
                      ? Text(
                          userName.trim()[0].toUpperCase(),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: AppColors.inkBlack,
                          ),
                        )
                      : const Icon(
                          Icons.person_rounded,
                          color: AppColors.inkBlack,
                          size: 26,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName.isNotEmpty ? userName : 'Belum diisi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Nama Panggilan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_rounded, size: 20),
                  tooltip: 'Ubah Nama',
                  onPressed: () => _showChangeNameDialog(userName),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section 2: Keamanan & PIN
          _buildSectionHeader('Keamanan & PIN'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                // Toggle Status PIN
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isPinEnabled
                              ? AppColors.primary
                              : AppColors.lightTextSecondary)
                          .withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isPinEnabled
                          ? Icons.lock_rounded
                          : Icons.lock_open_rounded,
                      color: isPinEnabled
                          ? AppColors.primary
                          : AppColors.lightTextSecondary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'Kunci Aplikasi dengan PIN',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    isPinEnabled ? 'PIN Aktif (4 digit)' : 'Tidak aktif',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                  value: isPinEnabled,
                  onChanged: (val) async {
                    if (!val) {
                      // Matikan PIN: Minta PIN saat ini dulu
                      final confirmed = await showVerifyPinSheet(
                        context,
                        title: 'Matikan PIN Keamanan',
                      );
                      if (confirmed) {
                        final security = ref.read(securityServiceProvider);
                        await security.disablePin();
                        await ref
                            .read(isPinEnabledProvider.notifier)
                            .setEnabled(false);
                        ref.read(isAppLockedProvider.notifier).state = false;

                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('PIN keamanan dinonaktifkan'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    } else {
                      // Aktifkan PIN: Buka CreatePinScreen
                      if (context.mounted) {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CreatePinScreen(),
                          ),
                        );
                      }
                    }
                  },
                ),

                if (isPinEnabled) ...[
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E7490).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.password_rounded,
                        color: Color(0xFF0E7490),
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Ubah PIN',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      final confirmed = await showVerifyPinSheet(
                        context,
                        title: 'Verifikasi PIN Lama',
                      );
                      if (confirmed && context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const CreatePinScreen(isChangingPin: true),
                          ),
                        );
                      }
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.help_outline_rounded,
                        color: Color(0xFFD97706),
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Ubah Pertanyaan Pemulihan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      final confirmed = await showVerifyPinSheet(
                        context,
                        title: 'Verifikasi PIN',
                      );
                      if (confirmed && context.mounted) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const RecoveryQuestionsScreen(isEditing: true),
                          ),
                        );
                      }
                    },
                  ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Section: Privasi Keuangan
        _buildSectionHeader('Privasi Keuangan'),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            children: [
              _buildPrivacyTile(
                title: 'Duit Utama',
                duitKey: 'utama',
                icon: Icons.shopping_basket_rounded,
                color: AppColors.duitHarian,
              ),
              const Divider(height: 1),
              _buildPrivacyTile(
                title: 'Duit Saldo',
                duitKey: 'saldo',
                icon: Icons.account_balance_wallet_rounded,
                color: AppColors.duitSaldo,
              ),
              const Divider(height: 1),
              _buildPrivacyTile(
                title: 'Duit Tabungan',
                duitKey: 'tabungan',
                icon: Icons.savings_rounded,
                color: AppColors.duitTabungan,
              ),
              const Divider(height: 1),
              _buildPrivacyTile(
                title: 'Duit Pencapaian',
                duitKey: 'pencapaian',
                icon: Icons.stars_rounded,
                color: AppColors.duitPencapaian,
              ),
              const Divider(height: 1),
              _buildPrivacyTile(
                title: 'Saldo Total (Semua)',
                duitKey: 'semua',
                icon: Icons.dashboard_rounded,
                color: AppColors.primary,
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Section: Tampilan & Tema
          _buildSectionHeader('Tampilan & Tema'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                _buildThemeTile(
                  context,
                  title: 'Ikuti Sistem',
                  subtitle: 'Menyesuaikan tampilan sistem perangkat Anda',
                  icon: Icons.brightness_auto_rounded,
                  modeValue: 'system',
                  currentMode: ref.watch(themeModeProvider),
                ),
                const Divider(height: 1),
                _buildThemeTile(
                  context,
                  title: 'Mode Terang',
                  subtitle: 'Tampilan cerah dan bersih',
                  icon: Icons.light_mode_rounded,
                  modeValue: 'light',
                  currentMode: ref.watch(themeModeProvider),
                ),
                const Divider(height: 1),
                _buildThemeTile(
                  context,
                  title: 'Mode Gelap',
                  subtitle: 'Tampilan nyaman di mata saat gelap',
                  icon: Icons.dark_mode_rounded,
                  modeValue: 'dark',
                  currentMode: ref.watch(themeModeProvider),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section: Cadangkan & Pulihkan
          _buildSectionHeader('Cadangkan & Pulihkan'),
          const SizedBox(height: 8),
          const BackupSettingsCard(),

          const SizedBox(height: 24),

          // Section 3: Data Aplikasi
          _buildSectionHeader('Data & Reset'),
          const SizedBox(height: 8),
          AppCard(
            padding: const EdgeInsets.all(8),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.expense.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.delete_forever_rounded,
                  color: AppColors.expense,
                  size: 20,
                ),
              ),
              title: Text(
                'Hapus Semua Data Aplikasi',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.expense,
                ),
              ),
              subtitle: Text(
                'Mengembalikan aplikasi ke pengaturan awal',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              onTap: _handleResetAllData,
            ),
          ),

          const SizedBox(height: 32),

          // Section 4: Informasi Versi
          Center(
            child: Column(
              children: [
                Text(
                  'MyDuitGweh v${AboutText.appVersion}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Aplikasi Pencatat Keuangan Pribadi Offline',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.darkTextSecondary.withValues(alpha: 0.7)
                        : AppColors.lightTextSecondary.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return BrutalSectionHeader(title: title);
  }

  Widget _buildThemeTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required String modeValue,
    required String currentMode,
  }) {
    final isSelected = currentMode == modeValue;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: BrutalIconBox(
        icon: icon,
        color: isSelected
            ? AppColors.primary
            : (isDark ? AppColors.darkCardAlt : AppColors.lightCardAlt),
        iconColor: isSelected
            ? AppColors.inkBlack
            : (isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary),
        size: 38,
        iconSize: 19,
      ),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
      ),
      trailing: isSelected
          ? Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.inkBlack, width: 1.2),
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 14,
                color: AppColors.inkBlack,
              ),
            )
          : null,
      onTap: () {
        ref.read(themeModeProvider.notifier).setThemeMode(modeValue);
      },
    );
  }

  Widget _buildPrivacyTile({
    required String title,
    required String duitKey,
    required IconData icon,
    required Color color,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isHidden = ref.watch(isDuitHiddenProvider(duitKey));

    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: BrutalIconBox(
        icon: isHidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
        color: color,
        iconColor: AppColors.contrastText(color),
        size: 38,
        iconSize: 19,
      ),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        isHidden ? 'Rp ••••••' : 'Nominal ditampilkan',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
      ),
      value: isHidden,
      onChanged: (val) async {
        await ref.read(duitHideBalanceProvider.notifier).setHidden(duitKey, val);
      },
    );
  }
}
