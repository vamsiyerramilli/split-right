import 'package:flutter/material.dart';
import '../theme/theme.dart';

class V2FilterChip extends StatelessWidget {
  const V2FilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          color: selected ? AppColors.textOnDark : context.appTextColor,
        ),
      ),
      selected: selected,
      onSelected: onSelected,
      selectedColor: AppColors.primary,
      backgroundColor: context.appHighlights,
      checkmarkColor: AppColors.textOnDark,
      showCheckmark: false,
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
    );
  }
}
