import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';
import '../constants/category_constants.dart';
import '../models/duit_type.dart';
import '../utils/formatters.dart';
import '../utils/icon_helper.dart';
import '../utils/save_action.dart';
import 'app_card.dart';
import 'neo_brutal.dart';
import '../../data/models/category_model.dart';
import '../../data/models/saving_goal_model.dart';
import '../../data/models/transaction_model.dart';
import '../../data/repositories/providers.dart';

/// Komponen terpadu item riwayat transaksi untuk seluruh layar:
/// Riwayat Utama, Duit Utama, Duit Saldo, Duit Tabungan, dan Duit Pencapaian.
class TransactionListItem extends ConsumerWidget {
  final TransactionItem transaction;
  final CategoryItem? category;
  final SavingGoalItem? goal;
  final VoidCallback? onTap;
  final bool showDelete;
  final bool enableSwipe;

  const TransactionListItem({
    super.key,
    required this.transaction,
    this.category,
    this.goal,
    this.onTap,
    this.showDelete = true,
    this.enableSwipe = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isIncome = transaction.type == 'income';

    // 1. Tentukan warna dan ikon kategori / pencapaian
    Color catColor;
    IconData catIcon;
    String titleText;

    if (transaction.ledger == 'goal' || transaction.goalId != null) {
      catColor = AppColors.duitPencapaian;
      catIcon = goal?.icon != null
          ? IconHelper.getIconData(goal!.icon)
          : Icons.emoji_events_rounded;
      if (transaction.ledger == 'goal' && !isIncome) {
        titleText = 'Keluar dari Pencapaian';
      } else {
        titleText =
            goal != null ? 'Setor: ${goal!.name}' : 'Setoran Pencapaian';
      }
    } else if (category != null) {
      catIcon = IconHelper.getIconData(category!.icon);
      if (category!.colorHex.isNotEmpty &&
          category!.colorHex != '#6B7280' &&
          category!.colorHex != '#B2BEC3') {
        catColor = IconHelper.parseColor(category!.colorHex);
      } else if (category!.name.toLowerCase() == 'lainnya') {
        catColor = const Color(0xFFB2BEC3);
      } else {
        catColor = CategoryConstants.getFallbackColor(
          category!.name,
          id: category!.id,
        );
      }
      titleText = category!.name;
    } else {
      catIcon = isIncome
          ? Icons.arrow_downward_rounded
          : Icons.arrow_upward_rounded;
      catColor = CategoryConstants.getFallbackColor(
        transaction.note ?? 'Umum',
        id: transaction.categoryId,
      );
      titleText = transaction.note?.isNotEmpty == true
          ? transaction.note!
          : (isIncome ? 'Pemasukan' : 'Pengeluaran');
    }

    final cardChild = AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      shadowOffset: const Offset(2.5, 2.5),
      onTap: onTap,
      child: Row(
        children: [
          // Ikon Kategori Kotak-Membulat Neo-Brutalisme dengan Warna Bawaan Cerah
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: catColor.withValues(alpha: isDark ? 0.28 : 0.2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDark ? catColor.withValues(alpha: 0.7) : AppColors.inkBlack,
                width: 1.4,
              ),
            ),
            child: Icon(catIcon, color: catColor, size: 20),
          ),
          const SizedBox(width: 12),

          // Judul Kategori & Catatan/Tanggal
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titleText,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (transaction.note != null &&
                    transaction.note!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    transaction.note!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  formatTanggal(transaction.date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Nominal Transaksi (+ Hijau / - Merah) dengan gaya tabular rapi
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isIncome ? '+' : '-'} ${formatRupiah(transaction.amount)}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: isIncome
                      ? (isDark ? AppColors.incomeBright : AppColors.income)
                      : AppColors.expense,
                ),
              ),
            ],
          ),

          // Tombol Hapus Tempat Sampah
          if (showDelete) ...[
            const SizedBox(width: 4),
            IconButton(
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              tooltip: 'Hapus Transaksi',
              onPressed: () => showDeleteTransactionDialog(
                context,
                ref,
                transaction,
                category: category,
                goal: goal,
              ),
            ),
          ],
        ],
      ),
    );

    if (!enableSwipe) {
      return cardChild;
    }

    return Dismissible(
      key: ValueKey('tx_item_${transaction.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) => showDeleteTransactionDialog(
        context,
        ref,
        transaction,
        category: category,
        goal: goal,
      ),
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.expense,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
            width: 1.6,
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Icon(Icons.delete_outline_rounded, color: Colors.white, size: 22),
            SizedBox(width: 6),
            Text(
              'Hapus',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      child: cardChild,
    );
  }
}

/// Dampak penghapusan [item] pada setiap saldo, satu baris per Duit.
Future<String> _describeDeletion(WidgetRef ref, TransactionItem item) async {
  final partner = await ref
      .read(transactionRepositoryProvider)
      .findTransferPartner(item);
  final goalId = item.goalId ?? partner?.goalId;
  final goal = goalId == null
      ? null
      : await ref.read(savingGoalRepositoryProvider).getSavingGoalById(goalId);

  final impacts = [
    for (final tx in [item, if (partner != null) partner])
      if (tx.ledger != 'goal')
        'Saldo ${DuitSelection.fromLedger(tx.ledger).label} akan '
            '${tx.type == 'income' ? 'berkurang' : 'bertambah'} '
            '${formatRupiah(tx.amount)}.',
    if (goal != null)
      'Duit terkumpul di target "${goal.name}" akan berkurang '
          '${formatRupiah(item.amount)}.',
  ];
  return impacts.isEmpty
      ? 'Saldo tidak berubah, hanya catatan ini yang dihapus.'
      : impacts.join('\n');
}

/// Menampilkan dialog konfirmasi penghapusan transaksi dengan rincian dan penjelasan dampak saldo.
Future<bool?> showDeleteTransactionDialog(
  BuildContext context,
  WidgetRef ref,
  TransactionItem item, {
  CategoryItem? category,
  SavingGoalItem? goal,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final impactMessage = await _describeDeletion(ref, item);
  if (!context.mounted) return false;

  final categoryName = goal?.name != null
      ? 'Setor: ${goal!.name}'
      : (category?.name ??
          (item.note?.isNotEmpty == true ? item.note! : 'Transaksi'));

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: NeoBrutal.dialogShape(isDark),
      title: Text(
        'Hapus Transaksi?',
        style: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rincian Singkat
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: NeoBrutal.insetDecoration(ctx),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  categoryName,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.type == "income" ? "Masuk" : "Keluar"}: ${formatRupiah(item.amount)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: item.type == 'income'
                        ? AppColors.income
                        : AppColors.expense,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatTanggal(item.date),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            impactMessage,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(
            'Batal',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w700,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.expense,
            foregroundColor: Colors.white,
            minimumSize: const Size(88, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
                width: 1.5,
              ),
            ),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            'Hapus',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );

  if (confirmed == true && context.mounted) {
    final repo = ref.read(transactionRepositoryProvider);
    final isDeleted = await SaveAction()
        .run(context, () => repo.deleteTransaction(item.id!));
    if (!isDeleted) return false;
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transaksi berhasil dihapus',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor: AppColors.darkAccent,
        ),
      );
    }
    return true;
  }
  return false;
}
