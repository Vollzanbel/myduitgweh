import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_labels.dart';
import '../../../core/widgets/widgets.dart';

class UserGuideScreen extends StatelessWidget {
  const UserGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    const guides = [
      _GuideSection(
        title: AppLabels.duitHarian,
        icon: Icons.shopping_basket_rounded,
        color: AppColors.duitHarian,
        summary:
            'Uang makan, jajan, transportasi, dan kebutuhan rutin sehari-hari.',
        steps: [
          'Catat setiap pengeluaran dan pemasukan harian lewat tombol "+" atau tombol Aksi Cepat.',
          'Pilih kategori yang sesuai agar pengeluaran terpetakan rapi.',
          'Gunakan menu "Atur Saldo" jika ingin menambah atau mengoreksi saldo kas harian Anda.',
        ],
      ),
      _GuideSection(
        title: AppLabels.duitSaldo,
        icon: Icons.account_balance_wallet_rounded,
        color: AppColors.duitSaldo,
        summary: 'Penyimpanan uang di Kas Tunai, Rekening Bank, dan E-Wallet.',
        steps: [
          'Catat pemasukan dan pengeluaran Duit Saldo secara langsung dengan nominal.',
          'Pantau perubahan saldo dan riwayat transaksi lintas periode.',
          'Atur atau sesuaikan saldo kapan saja lewat tombol "Atur Saldo".',
        ],
      ),
      _GuideSection(
        title: AppLabels.duitTabungan,
        icon: Icons.savings_rounded,
        color: AppColors.duitTabungan,
        summary: 'Tabungan masa depan, cadangan dana darurat, dan simpanan.',
        steps: [
          'Catat setoran tabungan secara berkala saat menyisihkan penghasilan.',
          'Catat penarikan tabungan saat dana dibutuhkan untuk keperluan penting.',
          'Pantau akumulasi total tabungan Anda di kartu ringkasan Duit Tabungan.',
        ],
      ),
      _GuideSection(
        title: AppLabels.duitPencapaian,
        icon: Icons.stars_rounded,
        color: AppColors.duitPencapaian,
        summary: 'Target barang atau impian yang ingin dibeli/diwujudkan.',
        steps: [
          'Buat target baru dengan nominal impian, tenggat waktu (opsional), dan ikon pilihan.',
          'Setor dana ke target: bisa setor mandiri atau memotong langsung dari Duit lainnya.',
          'Progress bar akan otomatis terisi menuju 100% saat target tercapai.',
          'Gunakan tombol "Reset Progres" jika ingin memulai kembali akumulasi target.',
          'Saat menghapus target yang masih berisi duit, pilih apakah duitnya sudah dipakai atau dipindahkan ke Duit lain.',
        ],
      ),
      _GuideSection(
        title: AppLabels.tabStatistik,
        icon: Icons.bar_chart_rounded,
        color: AppColors.brutalPurple,
        summary: 'Analisis visual perputaran uang dan diagram kategori.',
        steps: [
          'Lihat perbandingan total pemasukan, pengeluaran, dan selisih bersih.',
          'Gunakan filter periode: Mingguan, Bulanan, atau Tahunan.',
          'Periksa diagram lingkaran kategori untuk mengetahui pos pengeluaran terbesar Anda.',
        ],
      ),
      _GuideSection(
        title: 'Cadangkan Data (Backup)',
        icon: Icons.cloud_sync_rounded,
        color: AppColors.brutalCyan,
        summary: 'Keamanan dan keutuhan data keuangan Anda secara offline.',
        steps: [
          'Data Anda tersimpan di ponsel ini dan tidak dikirim ke pembuat aplikasi. Jika ponsel rusak atau hilang, data hanya bisa kembali dari cadangan.',
          'Buka Pengaturan, pilih "Cadangkan Data", lalu simpan berkasnya di luar ponsel, misalnya di penyimpanan online atau komputer.',
          'Untuk mengembalikannya, pilih "Pulihkan Data". Isi dan saldonya ditampilkan dulu sebelum data diganti.',
          'Aplikasi juga membuat "Salinan Otomatis" setiap hari, tetapi salinan ini ikut hilang jika aplikasi dicopot.',
        ],
      ),
    ];

    return DotGridBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            'Panduan Penggunaan',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          itemCount: guides.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final g = guides[index];

            return AppCard(
              padding: EdgeInsets.zero,
              child: Theme(
                data: Theme.of(context).copyWith(
                  dividerColor: Colors.transparent,
                ),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  leading: BrutalIconBox(
                    icon: g.icon,
                    color: g.color,
                    iconColor: AppColors.contrastText(g.color),
                    size: 42,
                    iconSize: 22,
                  ),
                  title: Text(
                    g.title,
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Text(
                      g.summary,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ),
                  children: [
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    ...g.steps.asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final step = entry.value;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: g.color,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: isDark
                                      ? AppColors.darkStrongBorder
                                      : AppColors.inkBlack,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                '$idx',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.contrastText(g.color),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                step,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  height: 1.45,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GuideSection {
  final String title;
  final IconData icon;
  final Color color;
  final String summary;
  final List<String> steps;

  const _GuideSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.summary,
    required this.steps,
  });
}
