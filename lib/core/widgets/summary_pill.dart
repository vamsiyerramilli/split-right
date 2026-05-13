import 'package:flutter/material.dart';
import '../theme/theme.dart';

class SummaryPill extends StatelessWidget {
  const SummaryPill({
    super.key,
    required this.label,
    required this.amountText,
    required this.selected,
    required this.amountColor,
    this.onTap,
  });
  final String label;
  final String amountText;
  final bool selected;
  final Color amountColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceElevated : AppColors.glass,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                : (isDark ? AppColors.darkBorder : AppColors.glassBorder),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: (isDark ? AppColors.darkGeneralText : AppColors.generalText).withValues(alpha: 0.6),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(amountText, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: amountColor)),
          ],
        ),
      ),
    );
  }
}
