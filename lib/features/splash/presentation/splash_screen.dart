import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/providers/backup_providers.dart';
import '../../../core/widgets/neo_brutal.dart';
import '../../../data/repositories/providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final minimumDisplay =
        Future<void>.delayed(const Duration(milliseconds: 1500));
    final isDataReady = await _openData();
    await minimumDisplay;
    if (!mounted) return;

    final prefs = ref.read(preferencesServiceProvider);
    if (isDataReady && !prefs.hasSeenOnboarding) {
      context.go('/panduan');
      return;
    }
    final next = isDataReady ? '/beranda' : '/pemulihan';
    context.go(prefs.isPinEnabled ? '/kunci-pin?lanjut=$next' : next);
  }

  /// Membuka database lebih dulu. Data dari versi lama diperbarui di sini,
  /// jadi masalahnya ketahuan sebelum pengguna melihat layar kosong.
  Future<bool> _openData() async {
    try {
      await ref
          .read(walletRepositoryProvider)
          .getAllWallets()
          .timeout(const Duration(seconds: 60));
      unawaited(ref.read(autoBackupProvider).run());
      return true;
    } catch (e) {
      debugPrint('[Database] $e');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DotGridBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 34),
            margin: const EdgeInsets.symmetric(horizontal: 28),
            decoration: NeoBrutal.cardDecoration(
              context,
              color: AppColors.primary,
              borderColor: AppColors.inkBlack,
              borderWidth: 2.2,
              shadowOffset: const Offset(5, 5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.inkBlack,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.inkBlack, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.white,
                        offset: Offset(3, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 52,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'MyDuitGweh',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: AppColors.inkBlack,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.inkBlack, width: 1.4),
                  ),
                  child: Text(
                    'Pencatat Keuangan Pribadi',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.inkBlack,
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
