import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_state_provider.dart';
import '../../../core/services/security_service.dart';
import '../../../core/services/total_reset_service.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/widgets/widgets.dart';
import 'create_pin_screen.dart';

class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key, this.next = '/beranda'});

  /// Halaman yang dibuka setelah PIN benar, jika tidak ada halaman di bawahnya.
  final String next;

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  String _enteredPin = '';
  String? _errorMessage;
  Timer? _countdownTimer;
  bool _isLockedOut = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _prepare() async {
    final security = ref.read(securityServiceProvider);
    try {
      if (!await security.isPinConfigured()) {
        await _openWithoutPin();
        return;
      }
    } catch (_) {
      // Pesannya baru ditampilkan jika PIN juga gagal diperiksa
    }
    await security.ready;
    if (mounted && security.isLockedOut) _startLockoutCountdown();
  }

  /// PIN yang tersimpan bisa hilang, misalnya setelah data dipindah ke HP baru.
  /// Tanpa ini pengguna terkunci selamanya dari catatannya sendiri.
  Future<void> _openWithoutPin() async {
    await ref.read(isPinEnabledProvider.notifier).setEnabled(false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('PIN Anda tidak ditemukan di HP ini, jadi kuncinya '
            'dimatikan. Buat PIN baru di Pengaturan.'),
        duration: Duration(seconds: 8),
      ),
    );
    _unlock();
  }

  void _unlock() {
    ref.read(isAppLockedProvider.notifier).state = false;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.next);
    }
  }

  void _startLockoutCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer =
        Timer.periodic(const Duration(seconds: 1), (_) => _updateLockout());
    _updateLockout();
  }

  void _updateLockout() {
    final seconds = ref.read(securityServiceProvider).lockoutSecondsRemaining;
    setState(() {
      _isLockedOut = seconds > 0;
      _enteredPin = '';
      _errorMessage =
          _isLockedOut ? SecurityService.lockoutMessage(seconds) : null;
    });
    if (!_isLockedOut) _countdownTimer?.cancel();
  }

  void _onDigitPressed(String digit) {
    if (_isLockedOut || _enteredPin.length >= 4) return;

    setState(() {
      _enteredPin += digit;
      _errorMessage = null;
    });
    if (_enteredPin.length == 4) _verifyPin();
  }

  void _onBackspacePressed() {
    // PIN yang sudah lengkap sedang diperiksa
    if (_isLockedOut || _enteredPin.isEmpty || _enteredPin.length == 4) return;

    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _errorMessage = null;
    });
  }

  Future<void> _verifyPin() async {
    final security = ref.read(securityServiceProvider);
    String? error;
    try {
      if (!await security.verifyPin(_enteredPin)) {
        error = security.wrongPinMessage;
      }
    } catch (e) {
      error = 'PIN tidak bisa diperiksa. Coba lagi. ($e)';
    }
    if (!mounted) return;

    if (error == null) {
      _unlock();
    } else if (security.isLockedOut) {
      _startLockoutCountdown();
    } else {
      setState(() {
        _errorMessage = error;
        _enteredPin = '';
      });
    }
  }

  // Dialog Lupa PIN: Pertanyaan Pemulihan & Reset Total
  Future<void> _handleForgotPin() async {
    final List<String>? questions;
    try {
      questions =
          await ref.read(securityServiceProvider).getRecoveryQuestions();
    } catch (e) {
      // Jangan menawarkan hapus data hanya karena pertanyaannya gagal dibaca
      if (mounted) {
        setState(() => _errorMessage =
            'Pertanyaan pemulihan tidak bisa dibaca. Coba lagi. ($e)');
      }
      return;
    }
    if (!mounted) return;

    if (questions != null) {
      await _showAnswerRecoveryDialog(questions);
    } else {
      await _showResetConfirmationFlow();
    }
  }

  Future<void> _showAnswerRecoveryDialog(List<String> questions) async {
    final q1 = questions[0];
    final q2 = questions[1];
    final ans1Ctrl = TextEditingController();
    final ans2Ctrl = TextEditingController();
    String? errorText;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.only(
                top: 24,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pertanyaan Pemulihan',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Jawab kedua pertanyaan untuk membuat PIN baru tanpa kehilangan data keuangan Anda.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Pertanyaan 1:',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      q1,
                      style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: ans1Ctrl,
                      decoration: const InputDecoration(hintText: 'Jawaban Anda...'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Pertanyaan 2:',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      q2,
                      style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: ans2Ctrl,
                      decoration: const InputDecoration(hintText: 'Jawaban Anda...'),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorText!,
                        style: const TextStyle(
                          color: AppColors.expense,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    PrimaryButton(
                      text: 'Verifikasi Jawaban',
                      onPressed: () async {
                        final ans1 = ans1Ctrl.text.trim();
                        final ans2 = ans2Ctrl.text.trim();

                        if (ans1.isEmpty || ans2.isEmpty) {
                          setModalState(() => errorText = 'Harap isi kedua jawaban');
                          return;
                        }

                        final messenger = ScaffoldMessenger.of(context);
                        final nav = Navigator.of(context);
                        final security = ref.read(securityServiceProvider);
                        String? error;
                        try {
                          if (!await security.verifyRecoveryAnswers(a1: ans1, a2: ans2)) {
                            error = security.wrongAnswerMessage;
                          }
                        } catch (e) {
                          error = 'Jawaban tidak bisa diperiksa. Coba lagi. ($e)';
                        }
                        if (!ctx.mounted) return;
                        if (error != null) {
                          setModalState(() => errorText = error);
                          return;
                        }

                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'Jawaban benar! Silakan buat PIN baru.',
                              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                            ),
                            backgroundColor: AppColors.income,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => const CreatePinScreen(isChangingPin: true),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _showResetConfirmationFlow();
                        },
                        child: Text(
                          'Saya benar-benar lupa -> Hapus Semua Data',
                          style: GoogleFonts.plusJakartaSans(
                            color: AppColors.expense,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showResetConfirmationFlow() async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.expense),
            const SizedBox(width: 8),
            Text(
              'Hapus Semua Data?',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Text(
          'SEMUA DATA AKAN HILANG PERMANEN DAN TIDAK BISA DIKEMBALIKAN:\n\n'
          '• Semua transaksi dan riwayat\n'
          '• Saldo, tabungan, dan target impian\n'
          '• Salinan Otomatis di dalam aplikasi\n'
          '• Seluruh pengaturan dan PIN keamanan\n\n'
          'Berkas cadangan yang sudah Anda simpan di luar aplikasi tidak ikut '
          'terhapus dan bisa dipulihkan setelah ini.',
          style: GoogleFonts.plusJakartaSans(fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );

    if (step1 != true || !mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        String input = '';
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final isMatch = input.trim() == 'HAPUS';
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text(
                'Ketik "HAPUS" untuk Konfirmasi',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  color: AppColors.expense,
                  fontSize: 16,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Untuk memastikan Anda benar-benar yakin, ketik kata HAPUS di bawah ini:',
                    style: GoogleFonts.plusJakartaSans(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      hintText: 'Ketik HAPUS',
                    ),
                    onChanged: (val) {
                      setDialogState(() {
                        input = val;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.expense,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isMatch ? () => Navigator.of(dialogCtx).pop(true) : null,
                  child: const Text('HAPUS SEMUA DATA'),
                ),
              ],
            );
          },
        );
      },
    );

    if (step2 == true && mounted) {
      await TotalResetService.performTotalReset(ref);
      if (mounted) {
        context.go('/panduan');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final userName = ref.watch(userNameProvider);

    return PopScope(
      canPop: false, // Jangan biarkan tombol back menutup layar kunci
      child: DotGridBackground(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        const SizedBox(height: 24),

                        // Ikon Gembok Kunci Neo-Brutalisme
                        const BrutalIconBox(
                          icon: Icons.lock_rounded,
                          color: AppColors.primary,
                          iconColor: AppColors.inkBlack,
                          size: 66,
                          iconSize: 32,
                          withShadow: true,
                        ),
                        const SizedBox(height: 16),

                        // Teks Sapaan & Instruksi
                        Text(
                          userName.isNotEmpty ? 'Halo, $userName!' : 'MyDuitGweh Terkunci',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Masukkan 4 digit PIN untuk membuka aplikasi',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                        const SizedBox(height: 24),

                        PinIndicator(filled: _enteredPin.length),

                        if (_errorMessage != null) ...[
                          const SizedBox(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24.0),
                            child: Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.plusJakartaSans(
                                color: AppColors.expense,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],

                        const Spacer(),

                        // Keypad Angka
                        NumericKeypad(
                          enabled: !_isLockedOut,
                          onDigitPressed: _onDigitPressed,
                          onBackspacePressed: _onBackspacePressed,
                        ),

                        const SizedBox(height: 12),

                        // Tombol Lupa PIN
                        TextButton(
                          onPressed: _handleForgotPin,
                          child: Text(
                            'Lupa PIN?',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.expense,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}
