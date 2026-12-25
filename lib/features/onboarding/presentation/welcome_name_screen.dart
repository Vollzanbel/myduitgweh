import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/widgets/widgets.dart';
import '../../backup/presentation/restore_dialog.dart';

class WelcomeNameScreen extends ConsumerStatefulWidget {
  const WelcomeNameScreen({super.key});

  @override
  ConsumerState<WelcomeNameScreen> createState() => _WelcomeNameScreenState();
}

class _WelcomeNameScreenState extends ConsumerState<WelcomeNameScreen> {
  final TextEditingController _nameController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submitName() async {
    final name = _nameController.text.trim();
    if (name.length < 2) {
      setState(() {
        _errorText = 'Nama wajib diisi minimal 2 karakter ya';
      });
      return;
    }

    // Simpan nama
    await ref.read(userNameProvider.notifier).updateName(name);

    if (mounted) {
      context.go('/pilihan-pin');
    }
  }

  Future<void> _handleRestoreOldData() async {
    final isRestored = await pickAndRestoreBackup(context);
    if (isRestored && mounted) _continueWithRestoredName();
  }

  void _continueWithRestoredName() {
    if (ref.read(userNameProvider).isNotEmpty) {
      context.go('/pilihan-pin');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data dipulihkan. Isi nama panggilan Anda untuk lanjut.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DotGridBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 36),

              // Ikon Maskot / Profil Neo-Brutalisme
              const BrutalIconBox(
                icon: Icons.waving_hand_rounded,
                color: AppColors.primary,
                iconColor: AppColors.inkBlack,
                size: 70,
                iconSize: 36,
                withShadow: true,
              ),
              const SizedBox(height: 26),

              // Judul & Deskripsi
              Text(
                'Selamat Datang di MyDuitGweh!',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Biar makin akrab dan catatan keuangan terasa personal, siapa nama panggilan Anda?',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 32),

              // Kolom Input Nama
              Text(
                'Nama Panggilan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  hintText: 'Contoh: Budi, Sarah, Rizky',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  errorText: _errorText,
                ),
                onChanged: (val) {
                  if (_errorText != null && val.trim().length >= 2) {
                    setState(() {
                      _errorText = null;
                    });
                  }
                },
                onSubmitted: (_) => _submitName(),
              ),

              const SizedBox(height: 44),

              // Tombol Lanjut
              PrimaryButton(
                text: 'Lanjut',
                onPressed: _submitName,
              ),

              const SizedBox(height: 16),

              Center(
                child: TextButton.icon(
                  onPressed: _handleRestoreOldData,
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: Text(
                    'Pernah memakai MyDuitGweh? Pulihkan data lama',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.primary : AppColors.brutalBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
