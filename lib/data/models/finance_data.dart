import 'category_model.dart';
import 'saving_goal_model.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';

/// Seluruh data keuangan aplikasi dalam satu paket, dipakai saat mencadangkan,
/// memulihkan, dan merapikan data. Setiap baris wajib sudah memiliki id.
class FinanceData {
  final List<WalletItem> wallets;
  final List<CategoryItem> categories;
  final List<SavingGoalItem> goals;
  final List<TransactionItem> transactions;

  const FinanceData({
    required this.wallets,
    required this.categories,
    required this.goals,
    required this.transactions,
  });

  /// True jika belum ada catatan apa pun yang layak dicadangkan.
  bool get isEmpty =>
      transactions.isEmpty &&
      goals.isEmpty &&
      wallets.every((w) => w.initialBalance == 0);

  /// Saldo satu Duit ('daily', 'balance', 'saving', atau 'goal').
  int balanceOf(String ledger) {
    if (ledger == 'goal') {
      return goals.fold(0, (sum, g) => sum + g.currentAmount);
    }
    final initial = wallets
        .where((w) => w.ledger == ledger)
        .fold(0, (sum, w) => sum + w.initialBalance);
    return transactions
        .where((t) => t.ledger == ledger)
        .fold(initial, (sum, t) => sum + _signed(t));
  }

  static int _signed(TransactionItem t) =>
      t.type == 'income' ? t.amount : -t.amount;

  /// Jumlah baris dan total nominal, untuk memastikan data tersimpan utuh.
  (int, int, int, int, int, int, int) get checksum => (
        wallets.length,
        categories.length,
        goals.length,
        transactions.length,
        wallets.fold(0, (sum, w) => sum + w.initialBalance),
        goals.fold(0, (sum, g) => sum + g.currentAmount),
        transactions.fold(0, (sum, t) => sum + _signed(t)),
      );
}
