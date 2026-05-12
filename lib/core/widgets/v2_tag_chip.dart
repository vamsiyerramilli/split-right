import 'package:flutter/material.dart';
import '../theme/theme.dart';
import '../utils/tag_colour.dart';

class V2TagChip extends StatelessWidget {
  const V2TagChip({
    super.key,
    required this.tagName,
    this.showRemove = false,
    this.onRemove,
    this.selected = false,
    this.onTap,
  });

  final String tagName;
  final bool showRemove;
  final VoidCallback? onRemove;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dotColor = colourForTag(tagName);
    final bg = selected ? AppColors.primary : AppColors.highlights;
    final textColor = selected ? AppColors.textOnDark : AppColors.generalText;
    return GestureDetector(
      onTap: onTap,
      child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            tagName,
            style: TextStyle(
              fontSize: 13,
              color: textColor,
            ),
          ),
          if (showRemove && onRemove != null) ...[
            const SizedBox(width: 2),
            GestureDetector(
              onTap: onRemove,
              child: Icon(
                Icons.close_rounded,
                size: 14,
                color: textColor,
              ),
            ),
          ],
        ],
      ),
    ));
  }
}
