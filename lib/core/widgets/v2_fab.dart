import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/theme.dart';

class V2Fab extends StatelessWidget {
  const V2Fab({
    super.key,
    required this.onPressed,
    this.label,
    this.icon = Icons.add_rounded,
    this.backgroundColor,
  });
  final VoidCallback onPressed;
  final String? label;
  final IconData icon;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.primary;
    void handlePress() {
      HapticFeedback.mediumImpact();
      onPressed();
    }

    if (label != null) {
      return FloatingActionButton.extended(
        onPressed: handlePress,
        backgroundColor: bg,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        icon: Icon(icon),
        label: Text(label!),
      );
    }
    return FloatingActionButton(
      onPressed: handlePress,
      backgroundColor: bg,
      foregroundColor: Colors.white,
      child: Icon(icon),
    );
  }
}
