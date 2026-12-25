import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/about_text.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DotGridBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            'Tentang Aplikasi',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            children: [
              const SizedBox(height: 12),

              // Logo & Identitas Aplikasi Neo-Brutalisme
              const BrutalIconBox(
                icon: Icons.account_balance_wallet_rounded,
                color: AppColors.primary,
                iconColor: AppColors.inkBlack,
                size: 86,
                iconSize: 44,
                withShadow: true,
              ),
              const SizedBox(height: 18),

              Text(
                AboutText.appName,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: NeoBrutal.pillDecoration(
                  context,
                  color: AppColors.primary,
                  radius: 6,
                  shadowOffset: const Offset(2, 2),
                ),
                child: Text(
                  'Versi ${AboutText.appVersion}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.inkBlack,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                AboutText.appTagline,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),

              const SizedBox(height: 24),

              // Kartu Deskripsi
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Text(
                  AboutText.appDescription,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    height: 1.6,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // Kartu Tentang Pembuat
              AppCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const BrutalIconBox(
                          icon: Icons.person_rounded,
                          color: AppColors.brutalCyan,
                          iconColor: AppColors.inkBlack,
                          size: 38,
                          iconSize: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Tentang Pembuat',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 14),

                    _buildInfoRow(
                      label: 'Pembuat',
                      value: AboutText.authorName,
                      icon: Icons.badge_outlined,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoRow(
                      label: 'Email',
                      value: AboutText.authorEmail,
                      icon: Icons.mail_outline_rounded,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 10),
                    _buildInfoRow(
                      label: 'WhatsApp',
                      value: AboutText.authorWhatsApp,
                      icon: Icons.chat_bubble_outline_rounded,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AboutText.authorBio,
                      // Miringnya dibuat Flutter, jadi tidak perlu berkas font
                      // tersendiri di assets/fonts
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        height: 1.5,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ).copyWith(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),
              Text(
                AboutText.copyright,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextSecondary.withValues(alpha: 0.7)
                      : AppColors.lightTextSecondary.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required String label,
    required String value,
    required IconData icon,
    required bool isDark,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
