import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/duit_type.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/icon_helper.dart';
import '../../../core/widgets/widgets.dart';
import '../providers/statistics_provider.dart';

class StatisticsScreen extends ConsumerWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(statsFilterProvider);
    final statsAsync = ref.watch(statisticsDataProvider);
    final activeDuit = ref.watch(activeDuitProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          activeDuit.isSemua
              ? 'Statistik Semua Duit'
              : 'Statistik ${activeDuit.label}',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Filter Jenis Catatan
              _buildLedgerFilter(context, ref, filter),

              const SizedBox(height: 12),

              // 1. Pemilih Periode & Panah Navigasi
              _buildPeriodSelector(context, ref, filter),

              const SizedBox(height: 10),

              statsAsync.when(
                data: (data) {
                  final isEmpty =
                      data.totalIncome == 0 && data.totalExpense == 0;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildPeriodNavigation(
                        context,
                        ref,
                        filter,
                        data.periodLabel,
                      ),

                      const SizedBox(height: 18),

                      if (isEmpty) ...[
                        const SizedBox(height: 16),
                        EmptyState(
                          title:
                              'Belum Ada Transaksi ${activeDuit.isSemua ? '' : activeDuit.label}',
                          message:
                              'Belum ada data ${activeDuit.isSemua ? '' : 'untuk ${activeDuit.label} '}pada periode ${data.periodLabel.toLowerCase()}.',
                          icon: Icons.bar_chart_rounded,
                        ),
                        const SizedBox(height: 40),
                      ] else ...[
                        // 2. Ringkasan: Pemasukan, Pengeluaran, dan Selisih
                        _buildSummaryCard(context, data),

                        const SizedBox(height: 22),

                        // 3. Donut Chart Pengeluaran per Kategori
                        _buildCategoryPieChartSection(context, ref, data),

                        const SizedBox(height: 22),

                        // 4. Bar Chart Perbandingan Pemasukan vs Pengeluaran
                        _buildComparisonBarChartSection(context, data),

                        const SizedBox(height: 22),

                        // 5. Daftar Pengeluaran Terbesar (Top 3)
                        _buildTopCategoriesSection(context, data),

                        const SizedBox(height: 32),
                      ],
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: ErrorState(
                    title: 'Gagal Memuat Statistik',
                    message:
                        'Tidak dapat menampilkan data statistik keuangan. Silakan coba lagi.',
                    onRetry: () => ref.invalidate(statisticsDataProvider),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Filter Jenis Catatan
  Widget _buildLedgerFilter(
    BuildContext context,
    WidgetRef ref,
    StatsFilter filter,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = [
      {
        'id': 'all',
        'label': 'Semua',
        'icon': Icons.all_inclusive_rounded,
        'color': AppColors.duitSemua,
      },
      {
        'id': 'daily',
        'label': 'Utama',
        'icon': Icons.today_rounded,
        'color': AppColors.duitHarian,
      },
      {
        'id': 'balance',
        'label': 'Saldo',
        'icon': Icons.account_balance_rounded,
        'color': AppColors.duitSaldo,
      },
      {
        'id': 'saving',
        'label': 'Tabungan',
        'icon': Icons.savings_rounded,
        'color': AppColors.duitTabungan,
      },
      {
        'id': 'goal',
        'label': 'Pencapaian',
        'icon': Icons.emoji_events_rounded,
        'color': AppColors.duitPencapaian,
      },
    ];

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final opt = options[index];
          final isSelected = filter.ledger == opt['id'];
          final chipColor = opt['color'] as Color;
          final fg = AppColors.contrastText(chipColor);

          return GestureDetector(
            onTap: () {
              final ledgerId = opt['id'] as String;
              ref.read(statsFilterProvider.notifier).state =
                  filter.copyWith(ledger: ledgerId);
              ref
                  .read(activeDuitProvider.notifier)
                  .select(DuitSelection.fromLedger(ledgerId));
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected
                    ? chipColor
                    : (isDark ? AppColors.darkCard : AppColors.lightCard),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected
                      ? (isDark ? AppColors.darkStrongBorder : AppColors.inkBlack)
                      : AppColors.borderFor(isDark),
                  width: 1.5,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.shadowFor(isDark),
                          offset: const Offset(2, 2),
                          blurRadius: 0,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    opt['icon'] as IconData,
                    size: 15,
                    color: isSelected
                        ? fg
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    opt['label'] as String,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isSelected
                          ? fg
                          : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.inkBlack),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // 1. Pemilih Periode: Minggu / Bulan / Tahun (Segmented Neo-Brutalisme)
  Widget _buildPeriodSelector(
    BuildContext context,
    WidgetRef ref,
    StatsFilter filter,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: NeoBrutal.pillDecoration(
        context,
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        shadowOffset: const Offset(2, 2),
      ),
      child: Row(
        children: [
          _buildPeriodTab(context, ref, 'Minggu', StatsPeriod.weekly, filter),
          _buildPeriodTab(context, ref, 'Bulan', StatsPeriod.monthly, filter),
          _buildPeriodTab(context, ref, 'Tahun', StatsPeriod.yearly, filter),
        ],
      ),
    );
  }

  Widget _buildPeriodTab(
    BuildContext context,
    WidgetRef ref,
    String title,
    StatsPeriod period,
    StatsFilter currentFilter,
  ) {
    final isSelected = currentFilter.period == period;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = isDark ? AppColors.primary : AppColors.inkBlack;
    final activeFg = isDark ? AppColors.inkBlack : Colors.white;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          ref.read(statsFilterProvider.notifier).state = StatsFilter(
            period: period,
            offset: 0,
            ledger: currentFilter.ledger,
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Text(
              title,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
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

  // Panah Geser Periode
  Widget _buildPeriodNavigation(
    BuildContext context,
    WidgetRef ref,
    StatsFilter filter,
    String periodLabel,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canGoForward = filter.offset < 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: NeoBrutal.pillDecoration(
        context,
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        shadowOffset: const Offset(2, 2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded, size: 24),
            visualDensity: VisualDensity.compact,
            onPressed: () {
              ref.read(statsFilterProvider.notifier).state = filter.copyWith(
                offset: filter.offset - 1,
              );
            },
          ),
          Expanded(
            child: Text(
              periodLabel,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.chevron_right_rounded,
              size: 24,
              color: canGoForward
                  ? (isDark ? Colors.white : AppColors.inkBlack)
                  : (isDark ? Colors.white24 : Colors.black26),
            ),
            visualDensity: VisualDensity.compact,
            onPressed: canGoForward
                ? () {
                    ref.read(statsFilterProvider.notifier).state =
                        filter.copyWith(offset: filter.offset + 1);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  // 2. Ringkasan: Kartu KPI Berwarna Neo-Brutalisme (Pemasukan, Pengeluaran, Selisih)
  Widget _buildSummaryCard(BuildContext context, StatisticsData data) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPositive = data.netDifference >= 0;
    final diffColor = isPositive
        ? (isDark ? AppColors.incomeBright : AppColors.income)
        : AppColors.expense;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: AppCard(
                color: AppColors.brutalMint,
                border: Border.all(
                  color:
                      isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
                  width: 1.6,
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PEMASUKAN',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.inkBlack.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedRupiahCounter(
                        amount: data.totalIncome,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: AppColors.inkBlack,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppCard(
                color: AppColors.brutalCoral,
                border: Border.all(
                  color:
                      isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
                  width: 1.6,
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PENGELUARAN',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedRupiahCounter(
                        amount: data.totalExpense,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AppCard(
          color: isDark ? AppColors.darkCard : AppColors.primary,
          border: Border.all(
            color: isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
            width: 1.6,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'SELISIH BERSIH',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color:
                      isDark ? AppColors.darkTextPrimary : AppColors.inkBlack,
                ),
              ),
              AnimatedRupiahCounter(
                amount: data.netDifference.abs(),
                prefix: isPositive ? '+ ' : '- ',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: isDark ? diffColor : AppColors.inkBlack,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 3. Donut Chart Pengeluaran per Kategori
  Widget _buildCategoryPieChartSection(
    BuildContext context,
    WidgetRef ref,
    StatisticsData data,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrutalSectionHeader(title: 'Proporsi Pengeluaran Kategori'),
          const SizedBox(height: 18),
          if (data.categoryExpenses.isEmpty || data.totalExpense <= 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Icon(
                      Icons.pie_chart_outline_rounded,
                      size: 46,
                      color: isDark ? Colors.white24 : Colors.black26,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Belum ada pengeluaran pada periode ini',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 180,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2.5,
                  centerSpaceRadius: 42,
                  sections: data.categoryExpenses.map((item) {
                    final color = IconHelper.parseColor(item.category.colorHex);
                    final pct = (item.percentage * 100).toStringAsFixed(0);
                    return PieChartSectionData(
                      color: color,
                      value: item.totalAmount.toDouble(),
                      title: '$pct%',
                      radius: 46,
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkStrongBorder
                            : AppColors.inkBlack,
                        width: 1.4,
                      ),
                      titleStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.contrastText(color),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: data.categoryExpenses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = data.categoryExpenses[index];
                final color = IconHelper.parseColor(item.category.colorHex);
                final pct = (item.percentage * 100).toStringAsFixed(1);

                return Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkStrongBorder
                              : AppColors.inkBlack,
                          width: 1.0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.category.name,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      ref.watch(hideBalanceProvider)
                          ? '$pct% (Rp ••••••)'
                          : '$pct% (${formatRupiah(item.totalAmount)})',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // 4. Bar Chart Perbandingan Pemasukan vs Pengeluaran
  Widget _buildComparisonBarChartSection(
    BuildContext context,
    StatisticsData data,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final points = data.comparisonPoints;
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }

    int maxVal = 0;
    for (final p in points) {
      if (p.income > maxVal) maxVal = p.income;
      if (p.expense > maxVal) maxVal = p.expense;
    }
    final double maxY = maxVal > 0 ? (maxVal * 1.25) : 100000;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: BrutalSectionHeader(title: 'Arus Kas Masuk vs Keluar'),
              ),
              Row(
                children: [
                  _buildLegendIndicator(context, 'Masuk', AppColors.brutalMint),
                  const SizedBox(width: 10),
                  _buildLegendIndicator(
                    context,
                    'Keluar',
                    AppColors.brutalCoral,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (val) => FlLine(
                    color: (isDark ? Colors.white : AppColors.inkBlack)
                        .withValues(alpha: 0.12),
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.borderFor(isDark),
                      width: 1.4,
                    ),
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx >= 0 && idx < points.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 6.0),
                            child: Text(
                              points[idx].label,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          );
                        }
                        return const SizedBox();
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(points.length, (i) {
                  final p = points[i];
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: p.income.toDouble(),
                        color: AppColors.brutalMint,
                        width: points.length > 7 ? 6 : 9,
                        borderSide: BorderSide(
                          color: AppColors.borderFor(isDark),
                          width: 1.0,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                      BarChartRodData(
                        toY: p.expense.toDouble(),
                        color: AppColors.brutalCoral,
                        width: points.length > 7 ? 6 : 9,
                        borderSide: BorderSide(
                          color: AppColors.borderFor(isDark),
                          width: 1.0,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendIndicator(
    BuildContext context,
    String label,
    Color color,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(
              color: isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
              width: 1.0,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // 5. Daftar Pengeluaran Terbesar (Top 3 Kategori — seperti kartu TOP MODELS referensi)
  Widget _buildTopCategoriesSection(
    BuildContext context,
    StatisticsData data,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BrutalSectionHeader(title: 'Pengeluaran Terbesar'),
        const SizedBox(height: 10),
        if (data.top3Categories.isEmpty)
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'Belum ada data pengeluaran',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: data.top3Categories.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = data.top3Categories[index];
              final color = IconHelper.parseColor(item.category.colorHex);
              final iconData = IconHelper.getIconData(item.category.icon);
              final pct = (item.percentage * 100).toStringAsFixed(1);

              return AnimatedListItem(
                index: index,
                child: AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark
                                    ? color.withValues(alpha: 0.7)
                                    : AppColors.inkBlack,
                                width: 1.4,
                              ),
                            ),
                            child: Icon(iconData, color: color, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.category.name,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '$pct% dari total pengeluaran',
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
                          MoneyText(
                            amount: item.totalAmount,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                              color: AppColors.expense,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      BrutalProgressBar(
                        value: item.percentage,
                        fillColor: color,
                        height: 10,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
