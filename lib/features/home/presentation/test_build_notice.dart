import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/widgets.dart';

/// Peringatan di Beranda versi uji, agar tidak dipakai mencatat sungguhan.
class TestBuildNotice extends StatelessWidget {
  const TestBuildNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const BrutalIconBox(
              icon: Icons.science_rounded,
              color: AppColors.brutalCoral,
              iconColor: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Ini versi uji, hanya untuk mencoba. Versi ini tidak bisa '
                'diperbarui, jadi jangan jadikan satu-satunya tempat catatan '
                'Anda.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
