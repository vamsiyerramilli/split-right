import 'package:flutter/material.dart';
import '../theme/theme.dart';
import '../utils/tag_colour.dart';

class V2TagChip extends StatelessWidget {
  const V2TagChip({
    super.key,
    required this.tagName,
    this.showRemove = false,
    this.onRemove,
  });

  final String tagName;
  final bool showRemove;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final dotColor = colourForTag(tagName);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.highlights,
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
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.generalText,
            ),
          ),
          if (showRemove && onRemove != null) ...[
            const SizedBox(width: 2),
            GestureDetector(
              onTap: onRemove,
              child: const Icon(
                Icons.close_rounded,
                size: 14,
                color: AppColors.generalText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
