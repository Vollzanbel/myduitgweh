import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/duit_type.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../data/models/wallet_model.dart';

/// Ke mana duit target pergi saat targetnya dihapus. `returnToWalletId` null
/// berarti sudah dipakai.
typedef CloseGoalChoice = ({int? returnToWalletId});

/// Meminta konfirmasi penghapusan [goal]. Jika targetnya masih berisi duit,
/// pengguna memilih dulu ke mana duit itu pergi.
///
/// Mengembalikan null jika dibatalkan.
Future<CloseGoalChoice?> showCloseGoalDialog(
  BuildContext context, {
  required SavingGoalItem goal,
  required List<WalletItem> wallets,
}) {
  final hasMoney = goal.currentAmount > 0;
  CloseGoalChoice? choice = hasMoney ? null : (returnToWalletId: null);
  final textStyle = GoogleFonts.plusJakartaSans(fontSize: 14);

  return showDialog<CloseGoalChoice>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Hapus Target?',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
        ),
        content: !hasMoney
            ? Text(
                'Apakah Anda yakin ingin menghapus target "${goal.name}"?',
                style: textStyle,
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Target "${goal.name}" masih berisi '
                    '${formatRupiah(goal.currentAmount)}. Duitnya ke mana?',
                    style: textStyle,
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<CloseGoalChoice>(
                    groupValue: choice,
                    onChanged: (value) => setState(() => choice = value),
                    child: Column(
                      children: [
                        RadioListTile<CloseGoalChoice>(
                          contentPadding: EdgeInsets.zero,
                          value: (returnToWalletId: null),
                          title: Text('Sudah dipakai', style: textStyle),
                          subtitle: const Text('Dicatat sebagai pengeluaran'),
                        ),
                        for (final wallet in wallets)
                          RadioListTile<CloseGoalChoice>(
                            contentPadding: EdgeInsets.zero,
                            value: (returnToWalletId: wallet.id),
                            title: Text(
                              'Pindahkan ke '
                              '${DuitSelection.fromLedger(wallet.ledger).label}',
                              style: textStyle,
                            ),
                          ),
                      ],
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
              backgroundColor: AppColors.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: choice == null ? null : () => Navigator.pop(ctx, choice),
            child: const Text('Hapus'),
          ),
        ],
      ),
    ),
  );
}
