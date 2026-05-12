import 'package:flutter/material.dart';
import '../theme/theme.dart';

class V2SectionHeader extends StatelessWidget {
  const V2SectionHeader({
    super.key,
    required this.label,
    this.summary,
    this.collapsed = false,
    this.onToggle,
  });
  final String label;
  final String? summary;
  final bool collapsed;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    Widget content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.generalText, letterSpacing: 0.3)),
          const Spacer(),
          if (summary != null)
            Text(summary!, style: TextStyle(fontSize: 12, color: AppColors.generalText.withValues(alpha: 0.6))),
          if (onToggle != null) ...[
            const SizedBox(width: 4),
            Icon(
              collapsed ? Icons.chevron_right_rounded : Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: AppColors.generalText,
            ),
          ],
        ],
      ),
    );
    if (onToggle != null) {
      return GestureDetector(onTap: onToggle, child: content);
    }
    return content;
  }
}
