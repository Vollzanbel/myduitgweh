import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';
import '../constants/app_labels.dart';
import '../models/duit_type.dart';
import '../providers/app_state_provider.dart';
import '../providers/backup_providers.dart';
import '../services/local_copies.dart';
import '../utils/currency_input_formatter.dart';
import '../utils/formatters.dart';
import '../utils/save_action.dart';
import 'neo_brutal.dart';
import 'verify_pin_sheet.dart';
import '../../data/repositories/providers.dart';

/// Menampilkan Bottom Sheet menu Atur Saldo sesuai Duit aktif
void showAturSaldoBottomSheet({
  required BuildContext context,
  required WidgetRef ref,
  required DuitSelection duit,
  int? preselectedWalletId,
}) {
  if (duit.isSemua) return;

  final isDarkOuter = Theme.of(context).brightness == Brightness.dark;

  showModalBottomSheet(
    context: context,
    shape: NeoBrutal.sheetShape(isDarkOuter),
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.borderFor(isDark),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  BrutalIconBox(
                    icon: Icons.tune_rounded,
                    color: duit.color,
                    size: 40,
                    iconSize: 20,
                    withShadow: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Atur Saldo ${duit.label}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 8),

              if (!duit.isPencapaian) ...[
                // 1. Tambah Saldo
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const BrutalIconBox(
                    icon: Icons.add_circle_outline_rounded,
                    color: AppColors.brutalMint,
                    iconColor: AppColors.inkBlack,
                    size: 38,
                    iconSize: 20,
                  ),
                  title: Text(
                    'Tambah Saldo',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    'Catat uang masuk ke ${duit.label}',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showTambahSaldoDialog(context, ref, duit, preselectedWalletId);
                  },
                ),

                // 2. Koreksi Saldo
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const BrutalIconBox(
                    icon: Icons.edit_note_rounded,
                    color: AppColors.brutalBlue,
                    iconColor: Colors.white,
                    size: 38,
                    iconSize: 20,
                  ),
                  title: Text(
                    'Koreksi Saldo',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Text(
                    'Sesuaikan saldo jika ada selisih dengan saldo nyata',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showKoreksiSaldoDialog(context, ref, duit, preselectedWalletId);
                  },
                ),

                // 3. Reset Saldo
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const BrutalIconBox(
                    icon: Icons.restart_alt_rounded,
                    color: AppColors.expense,
                    iconColor: Colors.white,
                    size: 38,
                    iconSize: 20,
                  ),
                  title: Text(
                    'Reset Saldo',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppColors.expense,
                    ),
                  ),
                  subtitle: Text(
                    'Kembalikan saldo ke Rp 0 atau hapus riwayat',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showResetSaldoDialog(context, ref, duit, preselectedWalletId);
                  },
                ),
              ] else ...[
                // Duit Pencapaian -> Reset Progres
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const BrutalIconBox(
                    icon: Icons.refresh_rounded,
                    color: AppColors.expense,
                    iconColor: Colors.white,
                    size: 38,
                    iconSize: 20,
                  ),
                  title: Text(
                    'Reset Progres Pencapaian',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppColors.expense,
                    ),
                  ),
                  subtitle: Text(
                    'Kembalikan jumlah terkumpul target ke Rp 0',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showResetGoalProgressDialog(context, ref);
                  },
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

// 1. DIALOG TAMBAH SALDO
Future<void> _showTambahSaldoDialog(
  BuildContext context,
  WidgetRef ref,
  DuitSelection duit,
  int? preselectedWalletId,
) async {
  final ledger = duit.ledgerKey ?? 'daily';
  final walletRepo = ref.read(walletRepositoryProvider);
  final internalWallet = await walletRepo.getOrCreateInternalWallet(ledger);
  final wallets = [internalWallet];
  int selectedWalletId = preselectedWalletId ?? internalWallet.id!;
  final amountController = TextEditingController();
  final noteController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final saving = SaveAction();

  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Tambah Saldo ${duit.label}',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wallets.length == 1 ? 'Tujuan:' : 'Pilih Tujuan:',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (wallets.length == 1)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCard : const Color(0xFFF2ECE1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                        child: Text(
                          wallets.first.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      )
                    else
                      DropdownButtonFormField<int>(
                        value: selectedWalletId,
                        items: wallets.map((w) {
                          return DropdownMenuItem<int>(
                            value: w.id!,
                            child: Text(w.name),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => selectedWalletId = val);
                        },
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      'Nominal (Rp):',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        CurrencyInputFormatter(),
                      ],
                      decoration: const InputDecoration(
                        hintText: 'Rp 0',
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      validator: (val) {
                        final parsed = CurrencyInputFormatter.parseRupiah(val ?? '');
                        if (parsed <= 0) return 'Nominal harus lebih dari 0';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Catatan (opsional):',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: noteController,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Tambah saldo awal / gaji',
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: duit.color,
                  foregroundColor: AppColors.contrastText(duit.color),
                  minimumSize: const Size(88, 42),
                ),
                onPressed: () async {
                  if (formKey.currentState?.validate() != true) return;
                  final amount = CurrencyInputFormatter.parseRupiah(amountController.text);
                  final note = noteController.text.trim();

                  final isSaved = await saving.run(
                    ctx,
                    () => ref.read(transactionRepositoryProvider).addBalance(
                          walletId: selectedWalletId,
                          amount: amount,
                          note: note.isNotEmpty ? note : 'Tambah Saldo',
                        ),
                  );
                  if (!isSaved) return;

                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Berhasil menambah saldo ${formatRupiah(amount)}'),
                        backgroundColor: AppColors.income,
                      ),
                    );
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      );
    },
  );
}

// 2. DIALOG KOREKSI SALDO
Future<void> _showKoreksiSaldoDialog(
  BuildContext context,
  WidgetRef ref,
  DuitSelection duit,
  int? preselectedWalletId,
) async {
  final ledger = duit.ledgerKey ?? 'daily';
  final walletRepo = ref.read(walletRepositoryProvider);
  final internalWallet = await walletRepo.getOrCreateInternalWallet(ledger);
  final wallets = [internalWallet];
  int selectedWalletId = preselectedWalletId ?? internalWallet.id!;
  int currentBalance = await ref.read(transactionRepositoryProvider).calculateWalletBalance(selectedWalletId);

  final actualController = TextEditingController(text: formatRupiah(currentBalance));
  final formKey = GlobalKey<FormState>();
  final saving = SaveAction();

  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final enteredActual = CurrencyInputFormatter.parseRupiah(actualController.text);
          final diff = enteredActual - currentBalance;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Koreksi Saldo ${duit.label}',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      wallets.length == 1 ? 'Tujuan:' : 'Pilih Tujuan:',
                      style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    if (wallets.length == 1)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCard : const Color(0xFFF2ECE1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                        child: Text(
                          wallets.first.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      )
                    else
                      DropdownButtonFormField<int>(
                        value: selectedWalletId,
                        items: wallets.map((w) {
                          return DropdownMenuItem<int>(
                            value: w.id!,
                            child: Text(w.name),
                          );
                        }).toList(),
                        onChanged: (val) async {
                          if (val != null) {
                            final newBal = await ref.read(transactionRepositoryProvider).calculateWalletBalance(val);
                            setState(() {
                              selectedWalletId = val;
                              currentBalance = newBal;
                              actualController.text = formatRupiah(newBal);
                            });
                          }
                        },
                      ),
                    const SizedBox(height: 14),
                    Text(
                      'Saldo Saat Ini: ${formatRupiah(currentBalance)}',
                      style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Saldo Nyata Sebenarnya (Rp):',
                      style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: actualController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        CurrencyInputFormatter(),
                      ],
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    if (diff != 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (diff > 0 ? AppColors.income : AppColors.expense).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          diff > 0
                              ? 'Selisih: +${formatRupiah(diff)} (Pemasukan Penyesuaian)'
                              : 'Selisih: -${formatRupiah(diff.abs())} (Pengeluaran Penyesuaian)',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: diff > 0 ? AppColors.income : AppColors.expense,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: duit.color,
                  foregroundColor: AppColors.contrastText(duit.color),
                  minimumSize: const Size(88, 42),
                ),
                onPressed: () async {
                  final actual = CurrencyInputFormatter.parseRupiah(actualController.text);
                  final isSaved = await saving.run(
                    ctx,
                    () => ref.read(transactionRepositoryProvider).correctBalance(
                          walletId: selectedWalletId,
                          actualBalance: actual,
                        ),
                  );
                  if (!isSaved) return;

                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(AppLabels.saldoDisesuaikan),
                        backgroundColor: AppColors.income,
                      ),
                    );
                  }
                },
                child: const Text('Terapkan Koreksi'),
              ),
            ],
          );
        },
      );
    },
  );
}

// 3. DIALOG RESET SALDO (2 PILIHAN)
Future<void> _showResetSaldoDialog(
  BuildContext context,
  WidgetRef ref,
  DuitSelection duit,
  int? preselectedWalletId,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.expense),
            const SizedBox(width: 8),
            Text(
              'Reset Saldo ${duit.label}',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pilih metode reset untuk ${duit.label}:',
              style: GoogleFonts.plusJakartaSans(fontSize: 14),
            ),
            const SizedBox(height: 16),

            // Opsi A
            InkWell(
              onTap: () {
                Navigator.pop(ctx);
                _executeResetWithHistory(context, ref, duit, preselectedWalletId);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'a. Reset ke Rp 0 & Simpan Riwayat',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Membuat transaksi penyesuaian agar saldo menjadi Rp 0. Semua riwayat lama tetap tersimpan.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Opsi B
            InkWell(
              onTap: () {
                Navigator.pop(ctx);
                _promptResetAndWipeHistory(context, ref, duit);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.expense.withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'b. Reset & Hapus Riwayat Duit Ini',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.expense,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Menghapus bersih seluruh transaksi ${duit.label} dan mengembalikan saldo ke Rp 0.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
        ],
      );
    },
  );
}

Future<void> _executeResetWithHistory(
  BuildContext context,
  WidgetRef ref,
  DuitSelection duit,
  int? preselectedWalletId,
) async {
  final ledger = duit.ledgerKey ?? 'daily';
  final isReset = await SaveAction().run(context, () async {
    final internalWallet = await ref
        .read(walletRepositoryProvider)
        .getOrCreateInternalWallet(ledger);
    await ref
        .read(transactionRepositoryProvider)
        .resetBalanceWithHistory(walletId: internalWallet.id!);
  });

  if (isReset && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saldo ${duit.label} berhasil direset ke Rp 0 (riwayat tersimpan).'),
        backgroundColor: AppColors.income,
      ),
    );
  }
}

Future<void> _promptResetAndWipeHistory(
  BuildContext context,
  WidgetRef ref,
  DuitSelection duit,
) async {
  final isPinEnabled = ref.read(isPinEnabledProvider);

  // Jika PIN aktif, minta PIN terlebih dahulu
  if (isPinEnabled) {
    final pinVerified = await showVerifyPinSheet(
      context,
      title: 'Verifikasi PIN',
    );
    if (!pinVerified) return;
  }

  if (!context.mounted) return;

  // Konfirmasi 2 Langkah: Ketik "RESET"
  final confirmController = TextEditingController();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final isMatch = confirmController.text.trim().toUpperCase() == 'RESET';

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Konfirmasi Hapus Riwayat',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700,
                color: AppColors.expense,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tindakan ini akan MENGHAPUS SEMUA TRANSAKSI pada ${duit.label}. '
                  'Data sebelum dihapus disalin dulu ke Pengaturan > Salinan '
                  'Otomatis.\n\nKetik kata "RESET" di bawah ini untuk melanjutkan:',
                  style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.45),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'Ketik RESET',
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  onChanged: (_) => setState(() {}),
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
                child: const Text('Hapus Riwayat'),
              ),
            ],
          );
        },
      );
    },
  );

  if (confirmed != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  try {
    // Tanpa salinan pengaman, riwayat tidak jadi dihapus
    await ref
        .read(backupServiceProvider)
        .saveSafetyCopy(LocalCopyKind.beforeWipe);
    await ref
        .read(transactionRepositoryProvider)
        .resetLedgerAndWipeHistory(ledger: duit.ledgerKey ?? 'daily');
    messenger.showSnackBar(
      SnackBar(
        content: Text('Riwayat dan saldo ${duit.label} berhasil direset bersih.'),
        backgroundColor: AppColors.expense,
      ),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('Riwayat tidak jadi dihapus: $e'),
        backgroundColor: AppColors.expense,
      ),
    );
  }
}

// 4. RESET PROGRES PENCAPAIAN
Future<void> _showResetGoalProgressDialog(BuildContext context, WidgetRef ref) async {
  final goals = await ref.read(savingGoalRepositoryProvider).getAllSavingGoals();
  if (goals.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Buat pencapaian dulu sebelum menyetor'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return;
  }

  int selectedGoalId = goals.first.id!;

  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Reset Progres Pencapaian',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  goals.length == 1 ? 'Target:' : 'Pilih Target:',
                  style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                if (goals.length == 1)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : const Color(0xFFF2ECE1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    child: Text(
                      '${goals.first.name} (${formatRupiah(goals.first.currentAmount)})',
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                  )
                else
                  DropdownButtonFormField<int>(
                    value: selectedGoalId,
                    items: goals.map((g) {
                      return DropdownMenuItem<int>(
                        value: g.id!,
                        child: Text('${g.name} (${formatRupiah(g.currentAmount)})'),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => selectedGoalId = val);
                    },
                  ),
                const SizedBox(height: 12),
                Text(
                  'Target tidak akan dihapus, hanya nominal yang terkumpul akan kembali menjadi Rp 0.',
                  style: GoogleFonts.plusJakartaSans(fontSize: 12, height: 1.4),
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
                  backgroundColor: AppColors.expense,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final isReset = await SaveAction().run(
                    ctx,
                    () => ref
                        .read(savingGoalRepositoryProvider)
                        .resetProgress(selectedGoalId),
                  );
                  if (!isReset) return;

                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(AppLabels.progresDireset),
                        backgroundColor: AppColors.expense,
                      ),
                    );
                  }
                },
                child: const Text('Reset Progres'),
              ),
            ],
          );
        },
      );
    },
  );
}
