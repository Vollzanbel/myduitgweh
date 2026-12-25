import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/category_constants.dart';
import '../../../core/models/duit_type.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/utils/currency_input_formatter.dart';
import '../../../core/utils/date_picker.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/icon_helper.dart';
import '../../../core/utils/name_length_formatter.dart';
import '../../../core/utils/save_action.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/models/wallet_model.dart';
import '../../../data/repositories/goal_deposit_note.dart';
import '../../../data/repositories/providers.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  final TransactionItem? transactionToEdit;
  final String? initialType;

  const AddTransactionScreen({
    super.key,
    this.transactionToEdit,
    this.initialType,
  });

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  Future<void> _showAddCustomCategoryDialog() async {
    final catNameCtrl = TextEditingController();
    final saving = SaveAction();
    String? errorText;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Kategori Baru (Lainnya)',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tulis nama kategori yang Anda inginkan:'),
                const SizedBox(height: 12),
                TextField(
                  controller: catNameCtrl,
                  autofocus: true,
                  inputFormatters: [
                    NameLengthFormatter(NameLengthFormatter.category),
                  ],
                  decoration: InputDecoration(
                    hintText: 'Nama kategori...',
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
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () async {
                  final name = catNameCtrl.text.trim();
                  if (name.length < 2) {
                    setDialogState(() => errorText = 'Nama kategori minimal 2 karakter');
                    return;
                  }

                  final catRepo = ref.read(categoryRepositoryProvider);
                  final fallbackHex = CategoryConstants.getFallbackColorHex(name);
                  final isSaved = await saving.run(ctx, () async {
                    _selectedCategoryId = await catRepo.insertCategory(
                      CategoryItem(
                        name: name,
                        icon: 'star_rounded',
                        colorHex: fallbackHex,
                        type: _type,
                        ledger: _ledger,
                      ),
                    );
                  });
                  if (!isSaved) return;

                  if (mounted) setState(() {});
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showQuickAddGoalDialog() async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final saving = SaveAction();
    String? errorText;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Buat Target Baru'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tentukan target impian Anda sebelum mulai menyetor.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Nama Target:'),
                const SizedBox(height: 6),
                TextField(
                  controller: titleCtrl,
                  inputFormatters: [
                    NameLengthFormatter(NameLengthFormatter.goal),
                  ],
                  decoration: InputDecoration(
                    hintText: 'Misal: Beli Laptop',
                    errorText: errorText,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Nominal Target yang Ingin Dicapai:'),
                const SizedBox(height: 6),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [CurrencyInputFormatter()],
                  decoration: const InputDecoration(
                    prefixText: 'Rp ',
                    hintText: '0',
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
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () async {
                  final title = titleCtrl.text.trim();
                  final target = CurrencyInputFormatter.parseRupiah(targetCtrl.text);
                  if (title.length < 2) {
                    setDialogState(() => errorText = 'Nama target minimal 2 karakter');
                    return;
                  }
                  if (target <= 0) {
                    setDialogState(() => errorText = 'Nominal target harus lebih dari Rp 0');
                    return;
                  }

                  final goalRepo = ref.read(savingGoalRepositoryProvider);
                  final isSaved = await saving.run(ctx, () async {
                    _selectedGoalId = await goalRepo.insertSavingGoal(
                      SavingGoalItem(
                        name: title,
                        targetAmount: target,
                        currentAmount: 0,
                        walletId: 1,
                        icon: 'stars_rounded',
                      ),
                    );
                  });
                  if (!isSaved) return;

                  if (mounted) setState(() => _errorMessage = null);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  late String _ledger; // 'daily', 'balance', 'saving', 'goal'
  late String _type; // 'expense' atau 'income'
  late TextEditingController _amountController;
  late TextEditingController _noteController;
  late DateTime _selectedDate;
  int? _selectedCategoryId;
  int? _selectedWalletId;
  int? _selectedGoalId;
  bool _deductFromWallet = false;
  String? _errorMessage;
  final _saving = SaveAction();

  /// Selesai setelah Duit sumber dari setoran yang diedit termuat.
  Future<void>? _depositSourceLoad;

  /// Setoran target bisa diedit dari sisi Pencapaian maupun Duit sumbernya.
  bool get _isEditingGoalDeposit {
    final edit = widget.transactionToEdit;
    return edit != null && (edit.ledger == 'goal' || edit.goalId != null);
  }

  Future<void> _loadDepositSource(TransactionItem edit) async {
    final outgoing =
        await ref.read(transactionRepositoryProvider).findTransferPartner(edit);
    if (outgoing != null && mounted) {
      setState(() {
        _deductFromWallet = true;
        _selectedWalletId = outgoing.walletId;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    final edit = widget.transactionToEdit;

    if (edit != null) {
      _ledger = _isEditingGoalDeposit ? 'goal' : edit.ledger;
      _type = _isEditingGoalDeposit ? 'income' : edit.type;
      _selectedDate = edit.date;
      _selectedCategoryId = edit.categoryId;
      _selectedGoalId = edit.goalId;
      if (edit.ledger == 'goal') {
        // Dompet pada sisi Pencapaian bukan Duit sumber, jadi cari pasangannya
        _depositSourceLoad = _loadDepositSource(edit);
      } else {
        _selectedWalletId = edit.walletId;
        _deductFromWallet = _isEditingGoalDeposit;
      }
    } else {
      final initial = widget.initialType;
      if (initial != null &&
          ['daily', 'balance', 'saving', 'goal'].contains(initial)) {
        _ledger = initial;
      } else {
        final currentDuit = ref.read(activeDuitProvider);
        _ledger = currentDuit.ledgerKey ?? 'daily';
      }

      if (initial == 'income' || initial == 'expense') {
        _type = initial!;
      } else {
        _type = _ledger == 'saving' ? 'income' : 'expense';
      }

      _selectedDate = DateTime.now();

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        ref
            .read(activeDuitProvider.notifier)
            .select(DuitSelection.fromLedger(_ledger));
        if (_ledger != 'goal' && _selectedWalletId == null) {
          final wallet = await ref.read(walletRepositoryProvider).getOrCreateInternalWallet(_ledger);
          if (mounted) {
            setState(() {
              _selectedWalletId = wallet.id;
            });
          }
        }
      });
    }

    final initialAmountText = edit != null
        ? CurrencyInputFormatter()
            .formatEditUpdate(
              TextEditingValue.empty,
              TextEditingValue(text: edit.amount.toString()),
            )
            .text
        : '';
    _amountController = TextEditingController(text: initialAmountText);
    _noteController = TextEditingController(
      text: _isEditingGoalDeposit
          ? GoalDepositNote.userNote(edit?.note)
          : edit?.note ?? '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await pickDate(
      context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _submit() async {
    String? problem;
    final isDone = await _saving.run(context, () async {
      problem = await _saveTransaction();
    });
    if (!isDone || !mounted) return;

    setState(() => _errorMessage = problem);
    if (problem != null) return;

    context.pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.transactionToEdit != null
              ? 'Transaksi diperbarui'
              : 'Transaksi berhasil dicatat',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppColors.darkAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Memeriksa lalu menyimpan isi formulir. Mengembalikan pesan untuk pengguna
  /// jika ada yang perlu dibetulkan, dan saat itu tidak ada yang disimpan.
  Future<String?> _saveTransaction() async {
    await _depositSourceLoad;
    final txRepo = ref.read(transactionRepositoryProvider);
    final edit = widget.transactionToEdit;
    final amount = CurrencyInputFormatter.parseRupiah(_amountController.text);
    final note = _noteController.text.trim();

    if (amount <= 0) return 'Nominal harus diisi dan lebih dari Rp 0';

    if (_ledger == 'goal') {
      final goalId = _selectedGoalId;
      if (goalId == null) return 'Pilih target pencapaian terlebih dahulu';
      if (_deductFromWallet && _selectedWalletId == null) {
        return 'Pilih duit yang akan dipotong saldonya';
      }
      final sourceWalletId = _deductFromWallet ? _selectedWalletId : null;
      final depositNote = note.isEmpty ? 'Setoran ke target' : note;

      if (edit == null) {
        await txRepo.depositToGoal(
          goalId: goalId,
          amount: amount,
          sourceWalletId: sourceWalletId,
          note: depositNote,
          date: _selectedDate,
        );
        return null;
      }
      final isUpdated = await txRepo.updateGoalDeposit(
        transactionId: edit.id!,
        goalId: goalId,
        amount: amount,
        sourceWalletId: sourceWalletId,
        note: depositNote,
        date: _selectedDate,
      );
      return isUpdated
          ? null
          : 'Target pencapaian tidak ditemukan. Pilih target lain.';
    }

    // Penarikan Duit Tabungan tidak boleh melebihi saldo tabungan
    if (_ledger == 'saving' && _type == 'expense') {
      final wasWithdrawal = edit?.ledger == 'saving' && edit?.type == 'expense';
      final available = await txRepo.calculateLedgerBalance('saving') +
          (wasWithdrawal ? edit!.amount : 0);
      if (amount > available) return 'Saldo tabungan tidak cukup';
    }

    final categoryId = _selectedCategoryId;
    if (categoryId == null) return 'Pilih kategori transaksi terlebih dahulu';

    // Gunakan dompet internal secara otomatis (tanpa perlu dipilih pengguna)
    final wallet = await ref
        .read(walletRepositoryProvider)
        .getOrCreateInternalWallet(_ledger);
    final tx = TransactionItem(
      id: edit?.id,
      type: _type,
      ledger: _ledger,
      amount: amount,
      categoryId: categoryId,
      walletId: wallet.id!,
      date: _selectedDate,
      note: note.isEmpty ? null : note,
      createdAt: edit?.createdAt ?? DateTime.now(),
    );

    if (edit == null) {
      await txRepo.insertTransaction(tx);
      return null;
    }
    return await txRepo.updateTransaction(tx)
        ? null
        : 'Transaksi ini sudah dihapus, jadi tidak bisa diperbarui.';
  }

  /// Alasan transaksi yang dibuka hanya bisa dihapus, atau null jika bisa
  /// diubah. Mengubah sebagian saja membuat saldo antar-Duit tidak cocok.
  String? _lockedReason(List<SavingGoalItem>? goals) {
    final edit = widget.transactionToEdit;
    if (edit == null) return null;

    if (edit.goalId != null) {
      final isGoalDeleted =
          goals != null && goals.every((g) => g.id != edit.goalId);
      return isGoalDeleted
          ? 'Target dari setoran ini sudah dihapus. Kalau salah catat, hapus '
              'setorannya dari Riwayat.'
          : null;
    }
    final isGoalWithdrawal = edit.ledger == 'goal' && edit.type == 'expense';
    return edit.transferPartnerId != null || isGoalWithdrawal
        ? 'Catatan ini mencatat duit yang pindah antar-Duit atau keluar dari '
            'target. Kalau salah catat, hapus dari Riwayat.'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isExpense = _type == 'expense';
    final activeTypeColor = isExpense ? AppColors.expense : AppColors.income;

    // Streams
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final walletsAsync = ref.watch(walletsStreamProvider);
    final goalsAsync = ref.watch(savingGoalsStreamProvider);
    final lockedReason = _lockedReason(goalsAsync.value);

    return DotGridBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          widget.transactionToEdit == null
              ? 'Tambah Transaksi'
              : 'Edit Transaksi',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
        ),
      ),
      body: lockedReason != null
          ? EmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Tidak Bisa Diubah',
              message: lockedReason,
              buttonText: 'Kembali',
              onButtonPressed: () => context.pop(),
            )
          : SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Pemilih Jenis Duit (Chip/Segmented di bagian paling atas)
              const BrutalSectionHeader(title: 'Pilih Duit'),
              const SizedBox(height: 8),
              _buildLedgerSelector(isDark),

              const SizedBox(height: 18),

              // 2. Segmented Tipe: Pengeluaran / Pemasukan (hanya untuk daily, balance, saving)
              if (_ledger != 'goal') ...[
                _buildTypeSelector(isDark, isExpense),
                const SizedBox(height: 18),
              ],

              // 3. Input Nominal Besar Neo-Brutalisme
              BrutalSectionHeader(
                title: _ledger == 'goal'
                    ? 'Nominal Setoran'
                    : 'Nominal Transaksi',
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: NeoBrutal.cardDecoration(
                  context,
                  borderWidth: 2.0,
                  shadowOffset: const Offset(3, 3),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Rp ',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: _ledger == 'goal'
                            ? AppColors.duitPencapaian
                            : activeTypeColor,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [CurrencyInputFormatter()],
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: '0',
                          hintStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: (isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary)
                                .withValues(alpha: 0.4),
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          filled: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.expense,
                  ),
                ),
              ],

              const SizedBox(height: 22),

              // 4. Kategori ATAU Pilihan Target Impian
              if (_ledger == 'goal') ...[
                _buildGoalSelector(goalsAsync, isDark),
              ] else ...[
                _buildCategorySelector(categoriesAsync, isDark),
              ],

              if (_ledger == 'goal') ...[
                const SizedBox(height: 22),
                _buildWalletSelector(walletsAsync, isDark),
              ],

              const SizedBox(height: 18),

              // 6. Pemilih Tanggal
              const BrutalSectionHeader(title: 'Tanggal'),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: NeoBrutal.pillDecoration(
                    context,
                    shadowOffset: const Offset(2.5, 2.5),
                  ),
                  child: Row(
                    children: [
                      const BrutalIconBox(
                        icon: Icons.calendar_today_rounded,
                        color: AppColors.primary,
                        iconColor: AppColors.inkBlack,
                        size: 32,
                        iconSize: 16,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatTanggal(_selectedDate),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.chevron_right_rounded, size: 20),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // 7. Kolom Catatan
              const BrutalSectionHeader(title: 'Catatan (Opsional)'),
              const SizedBox(height: 8),
              TextField(
                controller: _noteController,
                maxLines: 2,
                style: GoogleFonts.plusJakartaSans(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Tulis keterangan transaksi...',
                  hintStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // 8. Tombol Simpan
              PrimaryButton(
                text: widget.transactionToEdit == null
                    ? (_ledger == 'goal'
                        ? 'Setor ke Pencapaian'
                        : 'Simpan Transaksi')
                    : 'Perbarui Transaksi',
                onPressed: _submit,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    ),
    );
  }

  // Pemilih Jenis Catatan (Segmented Neo-Brutalisme)
  Widget _buildLedgerSelector(bool isDark) {
    final ledgers = [
      {'id': 'daily', 'label': 'Utama', 'icon': Icons.today_rounded},
      {
        'id': 'balance',
        'label': 'Saldo',
        'icon': Icons.account_balance_rounded
      },
      {'id': 'saving', 'label': 'Tabungan', 'icon': Icons.savings_rounded},
      {
        'id': 'goal',
        'label': 'Pencapaian',
        'icon': Icons.emoji_events_rounded
      },
    ];
    // Saat mengedit, setoran target dan transaksi biasa tidak bisa saling diubah
    if (widget.transactionToEdit != null) {
      ledgers.removeWhere((l) => (l['id'] == 'goal') != _isEditingGoalDeposit);
    }

    final activeBg = isDark ? AppColors.primary : AppColors.inkBlack;
    final activeFg = isDark ? AppColors.inkBlack : Colors.white;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: NeoBrutal.pillDecoration(
        context,
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        shadowOffset: const Offset(2, 2),
      ),
      child: Row(
        children: ledgers.map((l) {
          final isSelected = _ledger == l['id'];
          return Expanded(
            child: GestureDetector(
              onTap: () {
                if (_ledger != l['id']) {
                  setState(() {
                    _ledger = l['id'] as String;
                    _selectedCategoryId = null;
                    _selectedWalletId = null;
                    _selectedGoalId = null;
                    _errorMessage = null;

                    if (_ledger == 'saving') {
                      _type = 'income';
                    } else if (_ledger == 'goal') {
                      _type = 'income';
                    } else {
                      _type = 'expense';
                    }
                  });
                  ref
                      .read(activeDuitProvider.notifier)
                      .select(DuitSelection.fromLedger(l['id'] as String));
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? activeBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      l['icon'] as IconData,
                      size: 14,
                      color: isSelected
                          ? activeFg
                          : (isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary),
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        l['label'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isSelected
                              ? activeFg
                              : (isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // Pemilih Tipe Pengeluaran / Pemasukan (Neo-Brutalisme)
  Widget _buildTypeSelector(bool isDark, bool isExpense) {
    final expenseLabel = _ledger == 'saving' ? 'Penarikan' : 'Pengeluaran';
    final incomeLabel = _ledger == 'saving' ? 'Setoran' : 'Pemasukan';

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: NeoBrutal.pillDecoration(
        context,
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        shadowOffset: const Offset(2, 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_type != 'expense') {
                  setState(() {
                    _type = 'expense';
                    _selectedCategoryId = null;
                  });
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: isExpense ? AppColors.brutalCoral : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: isExpense
                      ? Border.all(
                          color: isDark
                              ? AppColors.darkStrongBorder
                              : AppColors.inkBlack,
                          width: 1.3,
                        )
                      : null,
                ),
                child: Center(
                  child: Text(
                    expenseLabel,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isExpense
                          ? Colors.white
                          : (isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_type != 'income') {
                  setState(() {
                    _type = 'income';
                    _selectedCategoryId = null;
                  });
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: !isExpense ? AppColors.brutalMint : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: !isExpense
                      ? Border.all(
                          color: isDark
                              ? AppColors.darkStrongBorder
                              : AppColors.inkBlack,
                          width: 1.3,
                        )
                      : null,
                ),
                child: Center(
                  child: Text(
                    incomeLabel,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: !isExpense
                          ? AppColors.inkBlack
                          : (isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Pemilih Kategori (Grid Kotak-Membulat Neo-Brutalisme dengan Warna Asli Cerah)
  Widget _buildCategorySelector(
    AsyncValue<List<CategoryItem>> categoriesAsync,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrutalSectionHeader(
          title: 'Pilih Kategori',
          trailing: TextButton.icon(
            onPressed: () => _showAddCustomCategoryDialog(),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('+ Lainnya'),
          ),
        ),
        const SizedBox(height: 10),
        categoriesAsync.when(
          data: (categories) {
            final filtered = categories
                .where((c) => c.ledger == _ledger && c.type == _type)
                .toList();

            if (filtered.isEmpty) {
              return EmptyState(
                title: 'Kategori Belum Ada',
                message: 'Belum ada kategori untuk jenis transaksi ini.',
                icon: Icons.category_outlined,
                buttonText: 'Buat Kategori Sekarang',
                onButtonPressed: () => _showAddCustomCategoryDialog(),
              );
            }

            if (_selectedCategoryId == null && filtered.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _selectedCategoryId == null) {
                  setState(() {
                    _selectedCategoryId = filtered.first.id;
                  });
                }
              });
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filtered.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 12,
                mainAxisSpacing: 14,
                childAspectRatio: 0.85,
              ),
              itemBuilder: (context, index) {
                final cat = filtered[index];
                final isSelected = cat.id == _selectedCategoryId;
                final Color catColor;
                if (cat.colorHex.isNotEmpty &&
                    cat.colorHex != '#6B7280' &&
                    cat.colorHex != '#B2BEC3') {
                  catColor = IconHelper.parseColor(cat.colorHex);
                } else if (cat.name.toLowerCase() == 'lainnya') {
                  catColor = const Color(0xFFB2BEC3);
                } else {
                  catColor = CategoryConstants.getFallbackColor(
                    cat.name,
                    id: cat.id,
                  );
                }

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedCategoryId = cat.id;
                      _errorMessage = null;
                    });
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: isSelected
                              ? catColor
                              : catColor.withValues(alpha: isDark ? 0.24 : 0.16),
                          border: Border.all(
                            color: isSelected
                                ? (isDark
                                    ? AppColors.darkStrongBorder
                                    : AppColors.inkBlack)
                                : (isDark
                                    ? catColor.withValues(alpha: 0.6)
                                    : AppColors.inkBlack),
                            width: isSelected ? 2.0 : 1.3,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.shadowFor(isDark),
                                    blurRadius: 0,
                                    offset: const Offset(2.5, 2.5),
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          IconHelper.getIconData(cat.icon),
                          color: isSelected
                              ? AppColors.contrastText(catColor)
                              : catColor,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cat.name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => ErrorState(
            isCompact: true,
            title: 'Gagal Memuat Kategori',
            message: 'Tidak dapat memuat kategori transaksi.',
            onRetry: () => ref.invalidate(categoriesStreamProvider),
          ),
        ),
      ],
    );
  }

  // Pemilih Target Impian (Pencapaian)
  Widget _buildGoalSelector(
    AsyncValue<List<SavingGoalItem>> goalsAsync,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih Target Impian',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 12),
        goalsAsync.when(
          data: (goals) {
            if (goals.isEmpty) {
              return EmptyState(
                title: 'Belum Ada Target Pencapaian',
                message: 'Buat target impian baru untuk mulai menyetor.',
                icon: Icons.emoji_events_outlined,
                buttonText: 'Buat Target Sekarang',
                onButtonPressed: () => _showQuickAddGoalDialog(),
              );
            }

            // Default pilih target pertama jika belum ada yang terpilih
            if (_selectedGoalId == null && goals.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _selectedGoalId == null) {
                  setState(() {
                    _selectedGoalId = goals.first.id;
                  });
                }
              });
            }

            return Column(
              children: goals.map((g) {
                final isSelected = g.id == _selectedGoalId;
                final iconData = IconHelper.getIconData(g.icon);

                return AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  border: isSelected
                      ? Border.all(color: const Color(0xFFF59E0B), width: 2)
                      : null,
                  onTap: () {
                    setState(() {
                      _selectedGoalId = g.id;
                      _errorMessage = null;
                    });
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          iconData,
                          color: const Color(0xFFF59E0B),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.name,
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatRupiah(g.currentAmount)} / ${formatRupiah(g.targetAmount)}',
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
                      Radio<int>(
                        value: g.id!,
                        groupValue: _selectedGoalId,
                        onChanged: (val) {
                          setState(() {
                            _selectedGoalId = val;
                            _errorMessage = null;
                          });
                        },
                        activeColor: const Color(0xFFF59E0B),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Text('Gagal memuat target: $err'),
        ),
      ],
    );
  }

  // Pemilih Dompet / Akun Penyimpanan
  Widget _buildWalletSelector(
    AsyncValue<List<WalletItem>> walletsAsync,
    bool isDark,
  ) {
    if (_ledger == 'goal') {
      // Untuk catatan pencapaian: opsi mandiri atau potong dompet
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Material sendiri agar efek sentuh tidak tertutup warna kotak
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Potong dari Duit lain',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  _deductFromWallet
                      ? 'Saldo Duit yang dipilih akan dikurangi sesuai setoran'
                      : 'Setoran mandiri (tanpa mengurangi saldo Duit lain)',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                value: _deductFromWallet,
                onChanged: (val) {
                  setState(() => _deductFromWallet = val);
                },
              ),
            ),
            if (_deductFromWallet) ...[
              const SizedBox(height: 10),
              walletsAsync.when(
                data: (wallets) {
                  if (_selectedWalletId == null && wallets.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _selectedWalletId == null) {
                        setState(() {
                          _selectedWalletId = wallets.first.id;
                        });
                      }
                    });
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        wallets.length == 1 ? 'Sumber:' : 'Pilih Sumber:',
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
                            color: isDark ? AppColors.darkBackground : const Color(0xFFF2ECE1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            DuitSelection.fromLedger(wallets.first.ledger).label,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        )
                      else
                        DropdownButtonFormField<int>(
                          value: _selectedWalletId,
                          decoration: const InputDecoration(isDense: true),
                          items: wallets.map((w) {
                            return DropdownMenuItem<int>(
                              value: w.id,
                              child:
                                  Text(DuitSelection.fromLedger(w.ledger).label),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() => _selectedWalletId = val);
                          },
                        ),
                    ],
                  );
                },
                loading: () => const Text('Memuat Duit...'),
                error: (e, _) => const Text('Gagal memuat Duit'),
              ),
            ],
          ],
        ),
      );
    }

    // Untuk daily, balance, saving: TIDAK ada pilihan akun.
    // Dompet internal digunakan secara otomatis di balik layar.
    return const SizedBox.shrink();
  }
}
