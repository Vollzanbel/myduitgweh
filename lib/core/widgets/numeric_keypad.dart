import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';

class NumericKeypad extends StatelessWidget {
  final ValueChanged<String> onDigitPressed;
  final VoidCallback onBackspacePressed;
  final Widget? leftActionButton;
  final bool enabled;

  const NumericKeypad({
    super.key,
    required this.onDigitPressed,
    required this.onBackspacePressed,
    this.leftActionButton,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildRow(context, ['1', '2', '3'], isDark),
        const SizedBox(height: 14),
        _buildRow(context, ['4', '5', '6'], isDark),
        const SizedBox(height: 14),
        _buildRow(context, ['7', '8', '9'], isDark),
        const SizedBox(height: 14),
        _buildBottomRow(context, isDark),
      ],
    );
  }

  Widget _buildRow(BuildContext context, List<String> digits, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map((digit) {
        return _buildKey(
          context: context,
          child: Text(
            digit,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.inkBlack,
            ),
          ),
          onTap: enabled ? () => onDigitPressed(digit) : null,
          isDark: isDark,
        );
      }).toList(),
    );
  }

  Widget _buildBottomRow(BuildContext context, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        SizedBox(
          width: 72,
          height: 64,
          child: Center(child: leftActionButton ?? const SizedBox.shrink()),
        ),
        _buildKey(
          context: context,
          child: Text(
            '0',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.inkBlack,
            ),
          ),
          onTap: enabled ? () => onDigitPressed('0') : null,
          isDark: isDark,
        ),
        _buildKey(
          context: context,
          child: Icon(
            Icons.backspace_outlined,
            size: 24,
            color: isDark ? AppColors.darkTextPrimary : AppColors.inkBlack,
          ),
          onTap: enabled ? onBackspacePressed : null,
          isDark: isDark,
          isActionButton: true,
        ),
      ],
    );
  }

  Widget _buildKey({
    required BuildContext context,
    required Widget child,
    required VoidCallback? onTap,
    required bool isDark,
    bool isActionButton = false,
  }) {
    final bgColor = isActionButton
        ? (isDark ? AppColors.darkCardAlt : AppColors.lightCardAlt)
        : (isDark ? AppColors.darkCard : Colors.white);

    return Container(
      width: 72,
      height: 64,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.borderFor(isDark),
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          splashColor: AppColors.primary.withValues(alpha: 0.35),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Empat kotak yang terisi sesuai jumlah digit PIN yang sudah diketik.
class PinIndicator extends StatelessWidget {
  const PinIndicator({super.key, required this.filled});

  final int filled;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (index) {
        final isFilled = index < filled;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            color: isFilled
                ? AppColors.primary
                : (isDark ? AppColors.darkCard : Colors.white),
            border: Border.all(
              color: AppColors.borderFor(isDark),
              width: 1.8,
            ),
            boxShadow: isFilled
                ? [
                    BoxShadow(
                      color: AppColors.shadowFor(isDark),
                      offset: const Offset(2, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }
}
