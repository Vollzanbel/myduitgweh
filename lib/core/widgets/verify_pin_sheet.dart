import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';
import '../providers/app_state_provider.dart';
import 'numeric_keypad.dart';

/// Meminta PIN saat ini sebelum tindakan penting.
/// Mengembalikan true hanya jika PIN-nya benar.
Future<bool> showVerifyPinSheet(
  BuildContext context, {
  required String title,
}) async {
  final isVerified = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _VerifyPinSheet(title: title),
  );
  return isVerified ?? false;
}

class _VerifyPinSheet extends ConsumerStatefulWidget {
  const _VerifyPinSheet({required this.title});

  final String title;

  @override
  ConsumerState<_VerifyPinSheet> createState() => _VerifyPinSheetState();
}

class _VerifyPinSheetState extends ConsumerState<_VerifyPinSheet> {
  String _pin = '';
  String? _error;

  Future<void> _addDigit(String digit) async {
    if (_pin.length >= 4) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length < 4) return;

    final security = ref.read(securityServiceProvider);
    String? error;
    try {
      if (!await security.verifyPin(_pin)) error = security.wrongPinMessage;
    } catch (e) {
      error = 'PIN tidak bisa diperiksa: $e';
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _pin = '';
        _error = error;
      });
    }
  }

  void _removeDigit() {
    if (_pin.isEmpty || _pin.length == 4) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: 20),
                Expanded(
                  child: Text(
                    widget.title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(context, false),
                ),
                const SizedBox(width: 8),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Ketik 4 digit PIN Anda saat ini'),
            const SizedBox(height: 20),
            PinIndicator(filled: _pin.length),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.expense,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 24),
            NumericKeypad(
              onDigitPressed: _addDigit,
              onBackspacePressed: _removeDigit,
            ),
          ],
        ),
      ),
    );
  }
}
