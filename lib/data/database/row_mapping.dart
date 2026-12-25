import 'package:drift/drift.dart';

import '../models/models.dart';
import 'app_database.dart';

Value<int> _idOrAuto(int? id) => id != null ? Value(id) : const Value.absent();

extension WalletRowMapping on Wallet {
  WalletItem toItem() => WalletItem(
        id: id,
        name: name,
        type: type,
        ledger: ledger,
        initialBalance: initialBalance,
        createdAt: createdAt,
      );
}

extension WalletItemMapping on WalletItem {
  WalletsCompanion toCompanion() => WalletsCompanion(
        id: _idOrAuto(id),
        name: Value(name),
        type: Value(type),
        ledger: Value(ledger),
        initialBalance: Value(initialBalance),
        createdAt: Value(createdAt),
      );
}

extension CategoryRowMapping on Category {
  CategoryItem toItem() => CategoryItem(
        id: id,
        name: name,
        icon: icon,
        colorHex: colorHex,
        type: type,
        ledger: ledger,
      );
}

extension CategoryItemMapping on CategoryItem {
  CategoriesCompanion toCompanion() => CategoriesCompanion(
        id: _idOrAuto(id),
        name: Value(name),
        icon: Value(icon),
        colorHex: Value(colorHex),
        type: Value(type),
        ledger: Value(ledger),
      );
}

extension SavingGoalRowMapping on SavingGoal {
  SavingGoalItem toItem() => SavingGoalItem(
        id: id,
        name: name,
        targetAmount: targetAmount,
        currentAmount: currentAmount,
        deadline: deadline,
        icon: icon ?? 'flag_rounded',
        walletId: walletId,
        note: note,
      );
}

extension SavingGoalItemMapping on SavingGoalItem {
  SavingGoalsCompanion toCompanion() => SavingGoalsCompanion(
        id: _idOrAuto(id),
        name: Value(name),
        targetAmount: Value(targetAmount),
        currentAmount: Value(currentAmount),
        deadline: Value(deadline),
        icon: Value(icon),
        walletId: Value(walletId),
        note: Value(note),
      );
}

extension TransactionRowMapping on Transaction {
  TransactionItem toItem() => TransactionItem(
        id: id,
        type: type,
        amount: amount,
        categoryId: categoryId,
        walletId: walletId,
        date: date,
        note: note,
        ledger: ledger,
        goalId: goalId,
        transferPartnerId: transferPartnerId,
        createdAt: createdAt,
      );
}

extension TransactionItemMapping on TransactionItem {
  TransactionsCompanion toCompanion() => TransactionsCompanion(
        id: _idOrAuto(id),
        type: Value(type),
        amount: Value(amount),
        categoryId: Value(categoryId),
        walletId: Value(walletId),
        date: Value(date),
        note: Value(note),
        ledger: Value(ledger),
        goalId: Value(goalId),
        transferPartnerId: Value(transferPartnerId),
        createdAt: Value(createdAt),
      );
}
