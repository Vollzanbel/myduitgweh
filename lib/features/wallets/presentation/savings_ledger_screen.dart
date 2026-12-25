import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_labels.dart';
import '../../../core/models/duit_type.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/utils/date_picker.dart';
import '../../../core/widgets/atur_saldo_sheet.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/providers.dart';

class SavingsLedgerScreen extends ConsumerStatefulWidget {
  const SavingsLedgerScreen({super.key});

  @override
  ConsumerState<SavingsLedgerScreen> createState() =>
      _SavingsLedgerScreenState();
}

class _SavingsLedgerScreenState extends ConsumerState<SavingsLedgerScreen> {
  int _offset = 0;
  DateTime _currentAnchor = DateTime.now();
  int _pagingLimit = 50;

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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final balanceAsync = ref.watch(ledgerBalanceStreamProvider('saving'));
    final transactionsAsync =
        ref.watch(transactionsByLedgerStreamProvider('saving'));
    final categoriesAsync = ref.watch(categoriesStreamProvider);

    final filterStr = ref.watch(historyFilterProvider);
    final filter = switch (filterStr) {
      'weekly' => HistoryFilter.weekly,
      'monthly' => HistoryFilter.monthly,
      'all' => HistoryFilter.all,
      _ => HistoryFilter.daily,
    };

    const accent = AppColors.duitTabungan;
    final fg = AppColors.contrastText(accent);

    return DotGridBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            AppLabels.duitTabungan,
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'Atur Saldo',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => showAturSaldoBottomSheet(
                context: context,
                ref: ref,
                duit: DuitSelection.tabungan,
              ),
            ),
            IconButton(
              tooltip: 'Tambah Transaksi',
              icon: const Icon(Icons.add_circle_outline_rounded),
              onPressed: () =>
                  context.push('/tambah-transaksi', extra: 'saving'),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(ledgerBalanceStreamProvider('saving'));
            ref.invalidate(transactionsByLedgerStreamProvider('saving'));
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // Filter Selector Tab Neo-Brutalisme
              SliverToBoxAdapter(
                child: Padding(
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
                        _buildFilterTab(
                          'Mingguan',
                          HistoryFilter.weekly,
                          filter,
                        ),
                        _buildFilterTab(
                          'Bulanan',
                          HistoryFilter.monthly,
                          filter,
                        ),
                        _buildFilterTab('Semua', HistoryFilter.all, filter),
                      ],
                    ),
                  ),
                ),
              ),

              // Bar Navigasi Periode
              SliverToBoxAdapter(
                child: PeriodNavigator(
                  filter: filter,
                  selectedDate: _currentAnchor,
                  offset: _offset,
                  onPrevious: () => _stepPeriod(-1, filter),
                  onNext: _offset < 0 ? () => _stepPeriod(1, filter) : null,
                  onResetToCurrent: _resetToCurrent,
                  onTapPeriod: filter != HistoryFilter.all
                      ? () => _pickDirectDate(filter)
                      : null,
                ),
              ),

              // Kartu Ringkasan Saldo Neo-Brutalisme
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: AppCard(
                    color: accent,
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkStrongBorder
                          : AppColors.inkBlack,
                      width: 2.0,
                    ),
                    shadowOffset: const Offset(4, 4),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'SALDO DUIT TABUNGAN',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: fg.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                ref.watch(isDuitHiddenProvider('tabungan'))
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                                size: 19,
                                color: fg,
                              ),
                              tooltip:
                                  ref.watch(isDuitHiddenProvider('tabungan'))
                                      ? 'Tampilkan Saldo'
                                      : 'Sembunyikan Saldo',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () => ref
                                  .read(duitHideBalanceProvider.notifier)
                                  .toggle('tabungan'),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => showAturSaldoBottomSheet(
                                context: context,
                                ref: ref,
                                duit: DuitSelection.tabungan,
                              ),
                              borderRadius: BorderRadius.circular(7),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      isDark ? AppColors.darkCard : Colors.white,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: isDark
                                        ? AppColors.darkStrongBorder
                                        : AppColors.inkBlack,
                                    width: 1.4,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.tune_rounded,
                                      size: 14,
                                      color: isDark
                                          ? Colors.white
                                          : AppColors.inkBlack,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Atur Saldo',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? Colors.white
                                            : AppColors.inkBlack,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        AnimatedCurrency(
                          amount: balanceAsync.value ?? 0,
                          duit: 'tabungan',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 31,
                            fontWeight: FontWeight.w900,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: fg,
                          ),
                        ),
                        const SizedBox(height: 14),

                        Builder(
                          builder: (context) {
                            final allTxs = transactionsAsync.value ?? [];
                            final filtered = allTxs
                                .where((t) => _isWithinFilter(t.date, filter))
                                .toList();
                            int inc = 0;
                            int exp = 0;
                            for (final t in filtered) {
                              if (t.type == 'income') inc += t.amount;
                              if (t.type == 'expense') exp += t.amount;
                            }

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    isDark ? AppColors.darkCard : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark
                                      ? AppColors.darkStrongBorder
                                      : AppColors.inkBlack,
                                  width: 1.4,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        const BrutalIconBox(
                                          icon: Icons.arrow_downward_rounded,
                                          color: AppColors.brutalMint,
                                          iconColor: AppColors.inkBlack,
                                          size: 28,
                                          iconSize: 14,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'SETORAN PERIODE',
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: isDark
                                                      ? AppColors
                                                          .darkTextSecondary
                                                      : AppColors
                                                          .lightTextSecondary,
                                                ),
                                              ),
                                              MoneyText(
                                                amount: inc,
                                                duit: 'tabungan',
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color: isDark
                                                      ? AppColors.incomeBright
                                                      : AppColors.income,
                                                ),
                                                alignment: Alignment.centerLeft,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    height: 28,
                                    width: 1.4,
                                    color: AppColors.borderFor(isDark),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        const BrutalIconBox(
                                          icon: Icons.arrow_upward_rounded,
                                          color: AppColors.brutalCoral,
                                          iconColor: Colors.white,
                                          size: 28,
                                          iconSize: 14,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'PENARIKAN PERIODE',
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: isDark
                                                      ? AppColors
                                                          .darkTextSecondary
                                                      : AppColors
                                                          .lightTextSecondary,
                                                ),
                                              ),
                                              MoneyText(
                                                amount: exp,
                                                duit: 'tabungan',
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.expense,
                                                ),
                                                alignment: Alignment.centerLeft,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Header Daftar Transaksi
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 6.0,
                  ),
                  child: BrutalSectionHeader(
                    title: 'Riwayat Duit Tabungan',
                    trailing: TextButton.icon(
                      onPressed: () =>
                          context.push('/tambah-transaksi', extra: 'saving'),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Tambah'),
                    ),
                  ),
                ),
              ),

              // Daftar Transaksi
              transactionsAsync.when(
                loading: () => const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => SliverFillRemaining(
                  child: ErrorState(
                    message: 'Gagal memuat duit tabungan: $err',
                    onRetry: () => ref.invalidate(
                      transactionsByLedgerStreamProvider('saving'),
                    ),
                  ),
                ),
                data: (txList) {
                  final filtered = txList
                      .where((t) => _isWithinFilter(t.date, filter))
                      .toList();

                  if (filtered.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.savings_outlined,
                        title: 'Belum Ada Transaksi di Periode Ini',
                        message: _offset < 0
                            ? 'Tidak ada catatan transaksi Duit Tabungan pada periode ini.'
                            : 'Mulai catat transaksi duit tabungan Anda untuk masa depan yang lebih aman.',
                        buttonText: _offset < 0
                            ? 'Kembali ke Periode Berjalan'
                            : 'Tambah Transaksi Pertama',
                        onButtonPressed: _offset < 0
                            ? _resetToCurrent
                            : () => context.push(
                                  '/tambah-transaksi',
                                  extra: 'saving',
                                ),
                      ),
                    );
                  }

                  final categories = categoriesAsync.value ?? [];
                  final categoryMap = {for (final c in categories) c.id: c};

                  final sorted = filtered.toList()
                    ..sort((a, b) => b.date.compareTo(a.date));

                  final displayList = sorted.take(_pagingLimit).toList();
                  final hasMore = sorted.length > displayList.length;

                  return SliverPadding(
                    padding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: 80,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          if (hasMore && index == displayList.length) {
                            return Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12.0),
                              child: Center(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() => _pagingLimit += 50);
                                  },
                                  icon: const Icon(
                                    Icons.expand_more_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'Muat Lebih Banyak (${sorted.length - displayList.length} tersisa)',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }

                          final tx = displayList[index];
                          final cat = categoryMap[tx.categoryId];

                          return TransactionListItem(
                            transaction: tx,
                            category: cat,
                            onTap: () =>
                                context.push('/tambah-transaksi', extra: tx),
                          );
                        },
                        childCount: displayList.length + (hasMore ? 1 : 0),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            border: Border(
              top: BorderSide(color: AppColors.borderFor(isDark), width: 1.6),
            ),
          ),
          child: SafeArea(
            child: PrimaryButton(
              text: '+ Catat Transaksi Tabungan',
              backgroundColor: accent,
              onPressed: () =>
                  context.push('/tambah-transaksi', extra: 'saving'),
            ),
          ),
        ),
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
    final activeBg = isDark ? AppColors.primary : AppColors.inkBlack;
    final activeFg = isDark ? AppColors.inkBlack : Colors.white;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          ref.read(historyFilterProvider.notifier).setFilter(filterOption.name);
          setState(() {
            _offset = 0;
            _currentAnchor = DateTime.now();
            _pagingLimit = 50;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isSelected
                    ? activeFg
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
