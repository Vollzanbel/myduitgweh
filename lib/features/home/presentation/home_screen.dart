import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_labels.dart';
import '../../../core/models/duit_type.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/utils/icon_helper.dart';
import '../../../core/widgets/atur_saldo_sheet.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/category_model.dart';
import '../../../data/repositories/providers.dart';
import '../../backup/presentation/backup_reminder_card.dart';
import '../providers/home_overview_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(homeOverviewProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final userName = ref.watch(userNameProvider);
    final activeDuit = ref.watch(activeDuitProvider);

    final categoryMap = <int, CategoryItem>{};
    categoriesAsync.whenData((categories) {
      for (final cat in categories) {
        if (cat.id != null) {
          categoryMap[cat.id!] = cat;
        }
      }
    });

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: overviewAsync.when(
          data: (data) {
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(homeOverviewProvider);
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18.0,
                  vertical: 14.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Header Neo-Brutalisme (Terinspirasi Top Bar Referensi)
                    _buildHeader(context, userName, activeDuit),

                    const SizedBox(height: 16),

                    // Filter Jenis Duit (Semua / Harian / Saldo / Tabungan / Pencapaian)
                    _buildLedgerFilterChips(context, ref, activeDuit),

                    const SizedBox(height: 16),

                    const BackupReminderCard(),

                    // 2. Kartu Besar Neo-Brutalisme Aksen Duit Aktif
                    _buildTotalBalanceCard(
                      context,
                      ref,
                      data,
                      activeDuit,
                      userName,
                    ),

                    const SizedBox(height: 22),

                    // 3. Baris Tombol Aksi Cepat
                    _buildQuickActionButtons(context, ref, activeDuit),

                    const SizedBox(height: 26),

                    // 4. Konten Beranda Menyesuaikan Duit Aktif
                    ..._buildDuitSpecificContent(
                      context,
                      ref,
                      data,
                      activeDuit,
                      userName,
                      categoryMap,
                    ),

                    const SizedBox(height: 28),
                  ],
                ),
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => ErrorState(
            title: 'Gagal Memuat Beranda',
            message:
                'Tidak dapat menampilkan ringkasan data keuangan. Silakan coba lagi.',
            onRetry: () => ref.invalidate(homeOverviewProvider),
          ),
        ),
      ),
    );
  }

  // 1. Header Neo-Brutalisme
  Widget _buildHeader(
    BuildContext context,
    String userName,
    DuitSelection activeDuit,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final greeting = userName.isNotEmpty ? 'Halo, $userName!' : 'Halo!';
    final badgeFg = AppColors.contrastText(activeDuit.color);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            children: [
              // Kotak Logo Ikonik (seperti kotak kuning BR pada referensi)
              BrutalIconBox(
                icon: activeDuit.icon,
                color: activeDuit.color,
                iconColor: badgeFg,
                size: 46,
                iconSize: 22,
                withShadow: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Label kecil berbentuk badge dengan format "MyDuitGweh (NamaDuit)"
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: activeDuit.color,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkStrongBorder
                              : AppColors.inkBlack,
                          width: 1.3,
                        ),
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        transitionBuilder: (child, animation) =>
                            FadeTransition(opacity: animation, child: child),
                        child: Text(
                          brandLabel(activeDuit),
                          key: ValueKey<String>(activeDuit.ledgerKey ?? 'semua'),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: badgeFg,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        // Tombol Menu Pojok Kanan Atas
        InkWell(
          onTap: () => _showHomeMenu(context),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 44,
            height: 44,
            decoration: NeoBrutal.pillDecoration(
              context,
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              shadowOffset: const Offset(2.5, 2.5),
            ),
            child: Icon(
              Icons.menu_rounded,
              color: isDark ? AppColors.darkTextPrimary : AppColors.inkBlack,
              size: 22,
            ),
          ),
        ),
      ],
    );
  }

  // Menu Bottom Sheet di Pojok Kanan Atas
  void _showHomeMenu(BuildContext context) {
    final isDarkOuter = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      shape: NeoBrutal.sheetShape(isDarkOuter),
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.borderFor(isDark),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const BrutalIconBox(
                    icon: Icons.menu_book_rounded,
                    color: AppColors.primary,
                    iconColor: AppColors.inkBlack,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: Text(
                    'Panduan Penggunaan',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    'Langkah memakai aplikasi per fitur',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/panduan-penggunaan');
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const BrutalIconBox(
                    icon: Icons.info_outline_rounded,
                    color: AppColors.brutalBlue,
                    iconColor: Colors.white,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: Text(
                    'Tentang',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    'Informasi pembuat dan versi aplikasi',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/tentang');
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const BrutalIconBox(
                    icon: Icons.settings_rounded,
                    color: AppColors.duitPencapaian,
                    iconColor: Colors.white,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: Text(
                    'Pengaturan',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    'Keamanan PIN, ubah nama, & data',
                    style: GoogleFonts.plusJakartaSans(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/pengaturan');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Filter Jenis Duit (Horizontal Neo-Brutalist Chips)
  Widget _buildLedgerFilterChips(
    BuildContext context,
    WidgetRef ref,
    DuitSelection activeDuit,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final options = [
      {
        'choice': DuitSelection.semua,
        'label': 'Semua',
        'icon': Icons.all_inclusive_rounded,
      },
      {
        'choice': DuitSelection.harian,
        'label': 'Harian',
        'icon': Icons.shopping_basket_rounded,
      },
      {
        'choice': DuitSelection.saldo,
        'label': 'Saldo',
        'icon': Icons.account_balance_wallet_rounded,
      },
      {
        'choice': DuitSelection.tabungan,
        'label': 'Tabungan',
        'icon': Icons.savings_rounded,
      },
      {
        'choice': DuitSelection.pencapaian,
        'label': 'Pencapaian',
        'icon': Icons.stars_rounded,
      },
    ];

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final opt = options[index];
          final choice = opt['choice'] as DuitSelection;
          final isSelected = activeDuit == choice;
          final activeFg = AppColors.contrastText(choice.color);

          return GestureDetector(
            onTap: () {
              ref.read(activeDuitProvider.notifier).select(choice);
              ref.read(activeLedgerFilterProvider.notifier).state =
                  choice.ledgerKey ?? 'all';
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected
                    ? choice.color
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
                        ? activeFg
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
                          ? activeFg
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

  // 2. Kartu Besar Neo-Brutalisme Aksen Duit Aktif
  Widget _buildTotalBalanceCard(
    BuildContext context,
    WidgetRef ref,
    HomeOverviewData data,
    DuitSelection activeDuit,
    String userName,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String balanceTitle;
    if (activeDuit.isHarian) {
      balanceTitle = 'Saldo Duit Utama';
    } else if (activeDuit.isSaldo) {
      balanceTitle = 'Total Saldo Simpanan';
    } else if (activeDuit.isTabungan) {
      balanceTitle = userName.isNotEmpty
          ? 'Total Tabungan $userName'
          : 'Total Duit Tabungan';
    } else if (activeDuit.isPencapaian) {
      balanceTitle = 'Total Terkumpul Pencapaian';
    } else {
      balanceTitle = 'Total Saldo Keseluruhan';
    }

    final accentColor = activeDuit.color;
    final fgColor = AppColors.contrastText(accentColor);
    final isHidden = ref.watch(hideBalanceProvider);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: NeoBrutal.cardDecoration(
        context,
        color: accentColor,
        borderColor: isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
        borderWidth: 2.0,
        shadowOffset: const Offset(4, 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  balanceTitle.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: fgColor.withValues(alpha: 0.85),
                  ),
                ),
              ),
              if (!activeDuit.isSemua) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    if (activeDuit.isPencapaian && data.savingGoals.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Buat pencapaian dulu sebelum menyetor'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                      return;
                    }
                    showAturSaldoBottomSheet(
                      context: context,
                      ref: ref,
                      duit: activeDuit,
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Opacity(
                    opacity:
                        (activeDuit.isPencapaian && data.savingGoals.isEmpty)
                            ? 0.5
                            : 1.0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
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
                            activeDuit.isPencapaian
                                ? Icons.refresh_rounded
                                : Icons.tune_rounded,
                            size: 13,
                            color: isDark ? Colors.white : AppColors.inkBlack,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            activeDuit.isPencapaian
                                ? 'Reset Progres'
                                : 'Atur Saldo',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : AppColors.inkBlack,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedRupiahCounter(
                    amount: data.totalBalance,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: fgColor,
                      letterSpacing: -0.8,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  isHidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: fgColor,
                  size: 22,
                ),
                tooltip: isHidden ? 'Tampilkan Saldo' : 'Sembunyikan Saldo',
                onPressed: () =>
                    ref.read(hideBalanceProvider.notifier).toggle(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Panel Pemasukan & Pengeluaran bergaya kotak metrik Neo-Brutalisme
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                // Pemasukan Bulan Ini
                Expanded(
                  child: Row(
                    children: [
                      const BrutalIconBox(
                        icon: Icons.arrow_downward_rounded,
                        color: AppColors.brutalMint,
                        iconColor: AppColors.inkBlack,
                        size: 30,
                        iconSize: 15,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PEMASUKAN',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                            AnimatedRupiahCounter(
                              amount: data.monthlyIncome,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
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
                    ],
                  ),
                ),
                Container(
                  height: 30,
                  width: 1.5,
                  color: AppColors.borderFor(isDark),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                ),
                // Pengeluaran Bulan Ini
                Expanded(
                  child: Row(
                    children: [
                      const BrutalIconBox(
                        icon: Icons.arrow_upward_rounded,
                        color: AppColors.brutalCoral,
                        iconColor: Colors.white,
                        size: 30,
                        iconSize: 15,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PENGELUARAN',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                            AnimatedRupiahCounter(
                              amount: data.monthlyExpense,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                                color: AppColors.expense,
                              ),
                            ),
                          ],
                        ),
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
  }

  // 3. Baris Tombol Aksi Cepat (Neo-Brutalist Square Cards)
  Widget _buildQuickActionButtons(
    BuildContext context,
    WidgetRef ref,
    DuitSelection activeDuit,
  ) {
    if (activeDuit.isPencapaian) {
      final goals = ref.watch(savingGoalsStreamProvider).value ?? [];
      final hasGoals = goals.isNotEmpty;

      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildActionButton(
            context: context,
            icon: Icons.savings_rounded,
            label: 'Setor',
            bgColor: hasGoals
                ? AppColors.duitPencapaian
                : AppColors.duitPencapaian.withValues(alpha: 0.35),
            onTap: () {
              if (!hasGoals) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Buat pencapaian dulu sebelum menyetor'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }
              context.push('/duit/pencapaian');
            },
          ),
          _buildActionButton(
            context: context,
            icon: Icons.add_circle_outline_rounded,
            label: 'Tambah Target',
            bgColor: AppColors.brutalCyan,
            onTap: () => context.push('/duit/pencapaian'),
          ),
          _buildActionButton(
            context: context,
            icon: Icons.receipt_long_rounded,
            label: 'Riwayat',
            bgColor: AppColors.brutalBlue,
            onTap: () => context.go('/riwayat'),
          ),
          _buildActionButton(
            context: context,
            icon: Icons.bar_chart_rounded,
            label: 'Statistik',
            bgColor: AppColors.primary,
            onTap: () => context.go('/statistik'),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildActionButton(
          context: context,
          icon: Icons.add_rounded,
          label: 'Pemasukan',
          bgColor: AppColors.brutalMint,
          onTap: () => context.push('/tambah-transaksi', extra: 'income'),
        ),
        _buildActionButton(
          context: context,
          icon: Icons.remove_rounded,
          label: 'Pengeluaran',
          bgColor: AppColors.brutalCoral,
          onTap: () => context.push('/tambah-transaksi', extra: 'expense'),
        ),
        _buildActionButton(
          context: context,
          icon: Icons.receipt_long_rounded,
          label: 'Riwayat',
          bgColor: AppColors.brutalBlue,
          onTap: () => context.go('/riwayat'),
        ),
        _buildActionButton(
          context: context,
          icon: Icons.bar_chart_rounded,
          label: 'Statistik',
          bgColor: AppColors.duitPencapaian,
          onTap: () => context.go('/statistik'),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = AppColors.contrastText(bgColor);

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: GestureDetector(
          onTap: onTap,
          child: Column(
            children: [
              Container(
                width: 54,
                height: 50,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.shadowFor(isDark),
                      offset: const Offset(2.5, 2.5),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Icon(icon, color: fg, size: 24),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 4. Konten Beranda Spesifik Sesuai Duit Aktif
  List<Widget> _buildDuitSpecificContent(
    BuildContext context,
    WidgetRef ref,
    HomeOverviewData data,
    DuitSelection activeDuit,
    String userName,
    Map<int, CategoryItem> categoryMap,
  ) {
    if (activeDuit.isSemua) {
      return [
        _buildWalletsSection(context, data, userName, 'Duit Saya'),
        const SizedBox(height: 24),
        _buildExpenseChartSection(context, data, activeDuit),
        const SizedBox(height: 24),
        _buildRecentTransactionsSection(context, data, categoryMap, activeDuit),
      ];
    } else if (activeDuit.isHarian) {
      return [
        _buildExpenseChartSection(context, data, activeDuit),
        const SizedBox(height: 24),
        _buildRecentTransactionsSection(context, data, categoryMap, activeDuit),
      ];
    } else if (activeDuit.isSaldo) {
      return [
        _buildWalletsSection(context, data, userName, 'Akun Duit Saldo'),
        const SizedBox(height: 24),
        _buildRecentTransactionsSection(context, data, categoryMap, activeDuit),
      ];
    } else if (activeDuit.isTabungan) {
      return [
        _buildWalletsSection(context, data, userName, 'Rekening Duit Tabungan'),
        const SizedBox(height: 24),
        _buildRecentTransactionsSection(context, data, categoryMap, activeDuit),
      ];
    } else {
      return [
        _buildGoalsSection(context, data),
        const SizedBox(height: 24),
        _buildRecentTransactionsSection(context, data, categoryMap, activeDuit),
      ];
    }
  }

  // Bagian Daftar Akun / Duit Saya (Kartu KPI Berwarna seperti Referensi)
  Widget _buildWalletsSection(
    BuildContext context,
    HomeOverviewData data,
    String userName,
    String sectionTitle,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (data.walletsWithBalance.isEmpty) {
      return const EmptyState(
        title: 'Belum Ada Akun',
        message: 'Belum ada akun yang terdaftar.',
        icon: Icons.account_balance_wallet_outlined,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrutalSectionHeader(
          title: sectionTitle,
          trailing: InkWell(
            onTap: () => context.go('/dompet'),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: NeoBrutal.pillDecoration(
                context,
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                radius: 6,
                borderWidth: 1.3,
                withShadow: false,
              ),
              child: Text(
                'Lihat semua',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color:
                      isDark ? AppColors.darkTextPrimary : AppColors.inkBlack,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: data.walletsWithBalance.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = data.walletsWithBalance[index];
              final w = item.wallet;
              final balance = item.balance;

              IconData walletIcon = Icons.account_balance_wallet_rounded;
              Color cardAccent = AppColors.primary;
              if (w.type == 'daily') {
                walletIcon = Icons.shopping_basket_rounded;
                cardAccent = AppColors.duitHarian;
              } else if (w.type == 'saving') {
                walletIcon = Icons.savings_rounded;
                cardAccent = AppColors.duitTabungan;
              } else {
                walletIcon = Icons.credit_card_rounded;
                cardAccent = AppColors.duitSaldo;
              }

              final fg = AppColors.contrastText(cardAccent);
              final displayName = (w.type == 'saving' && userName.isNotEmpty)
                  ? 'Tabungan $userName'
                  : w.name;

              return AppCard(
                width: 174,
                color: cardAccent,
                border: Border.all(
                  color:
                      isDark ? AppColors.darkStrongBorder : AppColors.inkBlack,
                  width: 1.6,
                ),
                padding: const EdgeInsets.all(13),
                onTap: () => context.go('/dompet'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppColors.inkBlack,
                              width: 1.2,
                            ),
                          ),
                          child: Icon(
                            walletIcon,
                            size: 15,
                            color: AppColors.inkBlack,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            displayName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: fg.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedRupiahCounter(
                        amount: balance,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // Bagian Daftar Target Pencapaian (Untuk Duit Pencapaian di Beranda)
  Widget _buildGoalsSection(BuildContext context, HomeOverviewData data) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goals = data.savingGoals;

    if (goals.isEmpty) {
      return EmptyState(
        title: 'Belum Ada Pencapaian',
        message: 'Belum ada pencapaian. Tentukan apa yang ingin kamu capai!',
        icon: Icons.stars_rounded,
        action: PrimaryButton(
          text: 'Buat Pencapaian Pertama',
          width: 240,
          onPressed: () => context.push('/duit/pencapaian'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrutalSectionHeader(
          title: 'Target Pencapaian',
          trailing: InkWell(
            onTap: () => context.push('/duit/pencapaian'),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: NeoBrutal.pillDecoration(
                context,
                color: AppColors.duitPencapaian,
                radius: 6,
                borderWidth: 1.3,
                withShadow: false,
              ),
              child: Text(
                'Lihat semua',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: goals.take(3).length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final g = goals[index];
            final progress = g.targetAmount > 0
                ? (g.currentAmount / g.targetAmount).clamp(0.0, 1.0)
                : 0.0;
            final percent = (progress * 100).toInt();

            return AppCard(
              padding: const EdgeInsets.all(14),
              onTap: () => context.push('/duit/pencapaian'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      BrutalIconBox(
                        icon: IconHelper.getIconData(g.icon),
                        color: AppColors.duitPencapaian,
                        iconColor: Colors.white,
                        size: 38,
                        iconSize: 19,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          g.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.duitPencapaian,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkStrongBorder
                                : AppColors.inkBlack,
                            width: 1.2,
                          ),
                        ),
                        child: Text(
                          '$percent%',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  BrutalProgressBar(
                    value: progress,
                    fillColor: AppColors.duitPencapaian,
                    height: 10,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Terkumpul: ',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                          MoneyText(
                            amount: g.currentAmount,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Target: ',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          MoneyText(
                            amount: g.targetAmount,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  // 5. Mini Grafik Garis Pengeluaran 7 Hari Terakhir (Terinspirasi Real-Time Activity Referensi)
  Widget _buildExpenseChartSection(
    BuildContext context,
    HomeOverviewData data,
    DuitSelection activeDuit,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final points = data.last7DaysExpenses;

    int maxExpense = 0;
    int totalWeekExpense = 0;
    for (final p in points) {
      totalWeekExpense += p.expenseAmount;
      if (p.expenseAmount > maxExpense) {
        maxExpense = p.expenseAmount;
      }
    }
    final double maxY = maxExpense > 0 ? (maxExpense * 1.25) : 100000;

    final spots = <FlSpot>[];
    for (int i = 0; i < points.length; i++) {
      spots.add(FlSpot(i.toDouble(), points[i].expenseAmount.toDouble()));
    }

    final strokeColor = isDark ? AppColors.primary : AppColors.inkBlack;
    final fillTint = activeDuit.color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrutalSectionHeader(
          title: 'Pengeluaran 7 Hari Terakhir',
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.expenseLight,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isDark ? AppColors.expense : AppColors.inkBlack,
                width: 1.2,
              ),
            ),
            child: MoneyText(
              amount: totalWeekExpense,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.expense,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.only(
            top: 20,
            right: 16,
            left: 16,
            bottom: 12,
          ),
          child: SizedBox(
            height: 150,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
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
                      width: 1.3,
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
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx >= 0 && idx < points.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 6.0),
                            child: Text(
                              points[idx].dayName,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10.5,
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
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: false,
                    color: strokeColor,
                    barWidth: 2.5,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, bar, index) =>
                          FlDotCirclePainter(
                        radius: 3.5,
                        color: fillTint,
                        strokeWidth: 1.6,
                        strokeColor: strokeColor,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          fillTint.withValues(alpha: 0.4),
                          fillTint.withValues(alpha: 0.05),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // 6. Bagian Transaksi Terakhir (5 Terbaru)
  Widget _buildRecentTransactionsSection(
    BuildContext context,
    HomeOverviewData data,
    Map<int, CategoryItem> categoryMap,
    DuitSelection activeDuit,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final transactions = data.recentTransactions;

    final title = activeDuit.isSemua
        ? 'Transaksi Terakhir'
        : 'Transaksi Terakhir ${activeDuit.label}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrutalSectionHeader(
          title: title,
          trailing: transactions.isNotEmpty
              ? InkWell(
                  onTap: () => context.go('/riwayat'),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: NeoBrutal.pillDecoration(
                      context,
                      color: isDark ? AppColors.darkCard : AppColors.lightCard,
                      radius: 6,
                      borderWidth: 1.3,
                      withShadow: false,
                    ),
                    child: Text(
                      'Lihat semua',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.inkBlack,
                      ),
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 10),
        if (transactions.isEmpty)
          EmptyState(
            title: 'Belum Ada Transaksi',
            message: activeDuit.isSemua
                ? 'Ayo catat pemasukan atau pengeluaran pertamamu!'
                : 'Belum ada transaksi tercatat untuk ${activeDuit.label}.',
            icon: Icons.receipt_long_outlined,
            action: PrimaryButton(
              text: 'Catat Transaksi Pertama',
              width: 240,
              onPressed: () => context.push('/tambah-transaksi'),
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: transactions.length,
            itemBuilder: (context, index) {
              final item = transactions[index];
              final category = categoryMap[item.categoryId];

              return AnimatedListItem(
                index: index,
                child: TransactionListItem(
                  transaction: item,
                  category: category,
                  showDelete: false,
                  enableSwipe: true,
                  onTap: () {
                    context.push('/tambah-transaksi', extra: item);
                  },
                ),
              );
            },
          ),
      ],
    );
  }
}
