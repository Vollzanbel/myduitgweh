import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/utils/date_picker.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/saving_goal_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/providers.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  int _offset = 0;
  DateTime _currentAnchor = DateTime.now();
  int _pagingLimit = 50;

  @override
  void initState() {
    super.initState();
    _currentAnchor = DateTime.now();
  }

  void _resetToCurrent() {
    setState(() {
      _offset = 0;
      _currentAnchor = DateTime.now();
      _pagingLimit = 50;
    });
  }

  void _stepPeriod(int delta, HistoryFilter filter) {
    if (filter == HistoryFilter.all) return;
    final newOffset = _offset + delta;
    if (newOffset > 0) return;

    final now = DateTime.now();
    DateTime newDate;
    if (filter == HistoryFilter.daily) {
      newDate = now.add(Duration(days: newOffset));
    } else if (filter == HistoryFilter.weekly) {
      newDate = now.add(Duration(days: newOffset * 7));
    } else {
      newDate = DateTime(now.year, now.month + newOffset, 1);
    }

    setState(() {
      _offset = newOffset;
      _currentAnchor = newDate;
      _pagingLimit = 50;
    });
  }

  Future<void> _pickDirectDate(HistoryFilter filter) async {
    final now = DateTime.now();
    final picked = await pickDate(
      context,
      initialDate: _currentAnchor.isAfter(now) ? now : _currentAnchor,
      firstDate: DateTime(2020),
      lastDate: now,
      helpText: filter == HistoryFilter.monthly
          ? 'Pilih Bulan/Tanggal'
          : (filter == HistoryFilter.weekly
              ? 'Pilih Minggu'
              : 'Pilih Tanggal'),
    );

    if (picked != null) {
      final today = DateTime(now.year, now.month, now.day);
      final pickedDay = DateTime(picked.year, picked.month, picked.day);

      int computedOffset = 0;
      if (filter == HistoryFilter.daily) {
        computedOffset = pickedDay.difference(today).inDays;
      } else if (filter == HistoryFilter.weekly) {
        final nowMonday = today.subtract(Duration(days: today.weekday - 1));
        final pickedMonday =
            pickedDay.subtract(Duration(days: pickedDay.weekday - 1));
        computedOffset =
            (pickedMonday.difference(nowMonday).inDays / 7).round();
      } else if (filter == HistoryFilter.monthly) {
        computedOffset =
            (picked.year - now.year) * 12 + (picked.month - now.month);
      }

      if (computedOffset > 0) computedOffset = 0;

      setState(() {
        _offset = computedOffset;
        _currentAnchor = picked;
        _pagingLimit = 50;
      });
    }
  }

  bool _isWithinFilter(DateTime date, HistoryFilter filter) {
    if (filter == HistoryFilter.all) return true;

    final target = _currentAnchor;
    switch (filter) {
      case HistoryFilter.daily:
        return date.year == target.year &&
            date.month == target.month &&
            date.day == target.day;
      case HistoryFilter.weekly:
        final monday = target.subtract(Duration(days: target.weekday - 1));
        final start = DateTime(monday.year, monday.month, monday.day);
        final end = DateTime(
          monday.year,
          monday.month,
          monday.day + 6,
          23,
          59,
          59,
          999,
        );
        return !date.isBefore(start) && !date.isAfter(end);
      case HistoryFilter.monthly:
        return date.year == target.year && date.month == target.month;
      case HistoryFilter.all:
        return true;
    }
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final itemDate = DateTime(date.year, date.month, date.day);

    if (itemDate == today) {
      return 'Hari ini - ${formatTanggal(date)}';
    } else if (itemDate == yesterday) {
      return 'Kemarin - ${formatTanggal(date)}';
    } else {
      return formatTanggal(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final goalsAsync = ref.watch(savingGoalsStreamProvider);

    final categoryMap = <int, CategoryItem>{};
    categoriesAsync.whenData((categories) {
      for (final cat in categories) {
        if (cat.id != null) {
          categoryMap[cat.id!] = cat;
        }
      }
    });

    final goalMap = <int, SavingGoalItem>{};
    goalsAsync.whenData((goals) {
      for (final g in goals) {
        if (g.id != null) {
          goalMap[g.id!] = g;
        }
      }
    });

    final activeDuit = ref.watch(activeDuitProvider);
    final filterStr = ref.watch(historyFilterProvider);
    final filter = switch (filterStr) {
      'weekly' => HistoryFilter.weekly,
      'monthly' => HistoryFilter.monthly,
      'all' => HistoryFilter.all,
      _ => HistoryFilter.daily,
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          activeDuit.isSemua
              ? 'Riwayat Semua Duit'
              : 'Riwayat ${activeDuit.label}',
        ),
      ),
      body: Column(
        children: [
          // 1. Segmented Filter Tab Neo-Brutalisme (Seperti bar Today|Week|Month|All di Referensi)
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 6.0),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: NeoBrutal.pillDecoration(
                context,
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                shadowOffset: const Offset(2, 2),
              ),
              child: Row(
                children: [
                  _buildFilterTab('Harian', HistoryFilter.daily, filter),
                  _buildFilterTab('Mingguan', HistoryFilter.weekly, filter),
                  _buildFilterTab('Bulanan', HistoryFilter.monthly, filter),
                  _buildFilterTab('Semua', HistoryFilter.all, filter),
                ],
              ),
            ),
          ),

          // 2. Bar Navigasi Periode
          PeriodNavigator(
            filter: filter,
            selectedDate: _currentAnchor,
            offset: _offset,
            onPrevious: () => _stepPeriod(-1, filter),
            onNext: _offset < 0 ? () => _stepPeriod(1, filter) : null,
            onResetToCurrent: _resetToCurrent,
            onTapPeriod:
                filter != HistoryFilter.all ? () => _pickDirectDate(filter) : null,
          ),

          const SizedBox(height: 4),

          // 3. Daftar Transaksi Dikelompokkan Per Tanggal
          Expanded(
            child: transactionsAsync.when(
              data: (allTransactions) {
                final filteredList = allTransactions.where((t) {
                  if (!activeDuit.isSemua && t.ledger != activeDuit.ledgerKey) {
                    return false;
                  }
                  return _isWithinFilter(t.date, filter);
                }).toList();

                if (filteredList.isEmpty) {
                  final duitTransactions = allTransactions.where((t) {
                    if (!activeDuit.isSemua &&
                        t.ledger != activeDuit.ledgerKey) {
                      return false;
                    }
                    return true;
                  }).toList();

                  DateTime? latestAvailableDate;
                  if (duitTransactions.isNotEmpty) {
                    duitTransactions.sort((a, b) => b.date.compareTo(a.date));
                    latestAvailableDate = duitTransactions.first.date;
                  }

                  return EmptyState(
                    title: 'Belum Ada Transaksi di Periode Ini',
                    message: _offset < 0
                        ? 'Tidak ada catatan transaksi pada periode yang sedang Anda lihat.'
                        : 'Mulai catat transaksi ${activeDuit.isSemua ? '' : 'untuk ${activeDuit.label} '}agar keuangan terpantau rapi.',
                    icon: Icons.receipt_long_outlined,
                    action: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_offset < 0) ...[
                          PrimaryButton(
                            text: 'Kembali ke Periode Berjalan',
                            width: 240,
                            onPressed: _resetToCurrent,
                          ),
                          if (latestAvailableDate != null) ...[
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () {
                                final now = DateTime.now();
                                final today =
                                    DateTime(now.year, now.month, now.day);
                                final targetDay = DateTime(
                                  latestAvailableDate!.year,
                                  latestAvailableDate.month,
                                  latestAvailableDate.day,
                                );
                                int computedOffset = 0;
                                if (filter == HistoryFilter.daily) {
                                  computedOffset =
                                      targetDay.difference(today).inDays;
                                } else if (filter == HistoryFilter.weekly) {
                                  final nowMonday = today.subtract(
                                    Duration(days: today.weekday - 1),
                                  );
                                  final tMonday = targetDay.subtract(
                                    Duration(days: targetDay.weekday - 1),
                                  );
                                  computedOffset =
                                      (tMonday.difference(nowMonday).inDays / 7)
                                          .round();
                                } else if (filter == HistoryFilter.monthly) {
                                  computedOffset =
                                      (latestAvailableDate.year - now.year) *
                                              12 +
                                          (latestAvailableDate.month -
                                              now.month);
                                }
                                if (computedOffset > 0) computedOffset = 0;
                                setState(() {
                                  _offset = computedOffset;
                                  _currentAnchor = latestAvailableDate!;
                                });
                              },
                              icon: const Icon(Icons.history_rounded, size: 16),
                              label: const Text('Lihat Periode Berisi Data'),
                            ),
                          ],
                        ] else ...[
                          PrimaryButton(
                            text: 'Tambah Transaksi',
                            width: 220,
                            onPressed: () => context.push(
                              '/tambah-transaksi',
                              extra: activeDuit.ledgerKey,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }

                int periodIncome = 0;
                int periodExpense = 0;
                for (final item in filteredList) {
                  if (!item.countsFor(activeDuit.ledgerKey)) continue;
                  if (item.type == 'income') {
                    periodIncome += item.amount;
                  } else {
                    periodExpense += item.amount;
                  }
                }

                final grouped = <String, List<TransactionItem>>{};
                for (final item in filteredList) {
                  final key =
                      '${item.date.year}-${item.date.month.toString().padLeft(2, '0')}-${item.date.day.toString().padLeft(2, '0')}';
                  grouped.putIfAbsent(key, () => []).add(item);
                }

                final sortedKeys = grouped.keys.toList()
                  ..sort((a, b) => b.compareTo(a));

                final displayKeys = sortedKeys.take(_pagingLimit).toList();
                final hasMore = sortedKeys.length > displayKeys.length;

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  itemCount: displayKeys.length + (hasMore ? 2 : 1),
                  itemBuilder: (context, index) {
                    // Header Ringkasan Periode Neo-Brutalisme
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: AppCard(
                                color: isDark
                                    ? AppColors.darkCard
                                    : AppColors.brutalMint
                                        .withValues(alpha: 0.35),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                shadowOffset: const Offset(2.5, 2.5),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PEMASUKAN PERIODE',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                        color: isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.inkBlack,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    MoneyText(
                                      amount: periodIncome,
                                      duit: activeDuit.storageKey,
                                      prefix: '+ ',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                        color: isDark
                                            ? AppColors.incomeBright
                                            : AppColors.income,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppCard(
                                color: isDark
                                    ? AppColors.darkCard
                                    : AppColors.expenseLight,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                shadowOffset: const Offset(2.5, 2.5),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PENGELUARAN PERIODE',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.5,
                                        color: isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.inkBlack,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    MoneyText(
                                      amount: periodExpense,
                                      duit: activeDuit.storageKey,
                                      prefix: '- ',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                        color: AppColors.expense,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    if (hasMore && index == displayKeys.length + 1) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16.0),
                        child: Center(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              setState(() {
                                _pagingLimit += 50;
                              });
                            },
                            icon: const Icon(Icons.expand_more_rounded, size: 18),
                            label: Text(
                              'Muat Lebih Banyak (${sortedKeys.length - displayKeys.length} tersisa)',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final groupIndex = index - 1;
                    final key = displayKeys[groupIndex];
                    final groupItems = grouped[key]!;
                    final groupDate = groupItems.first.date;

                    int dayIncome = 0;
                    int dayExpense = 0;
                    for (final item in groupItems) {
                      if (!item.countsFor(activeDuit.ledgerKey)) continue;
                      if (item.type == 'income') {
                        dayIncome += item.amount;
                      } else {
                        dayExpense += item.amount;
                      }
                    }
                    final netSubtotal = dayIncome - dayExpense;

                    return AnimatedListItem(
                      index: groupIndex,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header Tanggal & Subtotal bergaya bar tabel kuning/hitam Neo-Brutalisme
                          Padding(
                            padding: const EdgeInsets.only(
                              top: 8.0,
                              bottom: 8.0,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkCardAlt
                                        : AppColors.primary,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: AppColors.borderFor(isDark),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Text(
                                    _formatDateHeader(groupDate),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.inkBlack,
                                    ),
                                  ),
                                ),
                                MoneyText(
                                  amount: netSubtotal.abs(),
                                  duit: activeDuit.storageKey,
                                  prefix: netSubtotal >= 0 ? '+ ' : '- ',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                    color: netSubtotal >= 0
                                        ? (isDark
                                            ? AppColors.incomeBright
                                            : AppColors.income)
                                        : AppColors.expense,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          ...groupItems.map((item) {
                            final category = categoryMap[item.categoryId];
                            final goal = item.goalId != null
                                ? goalMap[item.goalId]
                                : null;

                            return TransactionListItem(
                              transaction: item,
                              category: category,
                              goal: goal,
                              onTap: () {
                                context.push(
                                  '/tambah-transaksi',
                                  extra: item,
                                );
                              },
                            );
                          }),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorState(
                title: 'Gagal Memuat Riwayat',
                message:
                    'Terjadi kendala saat mengambil riwayat transaksi. Silakan coba lagi.',
                onRetry: () => ref.invalidate(transactionsStreamProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab(
    String label,
    HistoryFilter filterOption,
    HistoryFilter currentFilter,
  ) {
    final isSelected = currentFilter == filterOption;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final selectedBg = isDark ? AppColors.primary : AppColors.inkBlack;
    final selectedFg = isDark ? AppColors.inkBlack : Colors.white;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          ref
              .read(historyFilterProvider.notifier)
              .setFilter(filterOption.name);
          setState(() {
            _offset = 0;
            _currentAnchor = DateTime.now();
            _pagingLimit = 50;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? selectedBg : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isSelected
                    ? selectedFg
                    : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
