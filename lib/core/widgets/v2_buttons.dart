import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/theme.dart';

/// Base stateful widget that handles scale press animation and haptics.
class _ScaleButton extends StatefulWidget {
  const _ScaleButton({
    required this.onPressed,
    required this.child,
    required this.minHeight,
    required this.minWidth,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderRadius,
    this.side = BorderSide.none,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final double minHeight;
  final double? minWidth;
  final Color backgroundColor;
  final Color foregroundColor;
  final double borderRadius;
  final BorderSide side;

  @override
  State<_ScaleButton> createState() => _ScaleButtonState();
}

class _ScaleButtonState extends State<_ScaleButton> {
  bool _pressed = false;

  void _handleTapDown(TapDownDetails _) {
    if (widget.onPressed == null) return;
    setState(() => _pressed = true);
    HapticFeedback.mediumImpact();
  }

  void _handleTapUp(TapUpDetails _) {
    setState(() => _pressed = false);
    widget.onPressed?.call();
  }

  void _handleTapCancel() {
    setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final opacity = widget.onPressed == null ? 0.5 : 1.0;

    return AnimatedScale(
      scale: _pressed ? 0.95 : 1.0,
      duration: const Duration(milliseconds: 80),
      child: Opacity(
        opacity: opacity,
        child: GestureDetector(
          onTapDown: _handleTapDown,
          onTapUp: _handleTapUp,
          onTapCancel: _handleTapCancel,
          child: Material(
            color: widget.backgroundColor,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            clipBehavior: Clip.antiAlias,
            child: Container(
              constraints: BoxConstraints(
                minHeight: widget.minHeight,
                minWidth: widget.minWidth ?? 0,
              ),
              decoration: BoxDecoration(
                border: widget.side != BorderSide.none
                    ? Border.fromBorderSide(widget.side)
                    : null,
                borderRadius: BorderRadius.circular(widget.borderRadius),
              ),
              child: InkWell(
                onTap: widget.onPressed,
                overlayColor: WidgetStateProperty.all(
                  widget.foregroundColor.withValues(alpha: 0.12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _buttonLabel(String label, Color color, {double fontSize = 17}) {
  return Text(
    label,
    style: TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      color: color,
    ),
  );
}

/// Filled primary button — AppColors.primary background, white text.
class V2PrimaryButton extends StatelessWidget {
  const V2PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.minWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final double? minWidth;

  @override
  Widget build(BuildContext context) {
    return _ScaleButton(
      onPressed: onPressed,
      minHeight: 52,
      minWidth: minWidth,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      borderRadius: 14,
      child: Center(child: _buttonLabel(label, Colors.white)),
    );
  }
}

/// Glass button — transparent bg with primary border and primary text.
class V2GlassButton extends StatelessWidget {
  const V2GlassButton({
    super.key,
    required this.label,
    this.onPressed,
    this.minWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final double? minWidth;

  @override
  Widget build(BuildContext context) {
    return _ScaleButton(
      onPressed: onPressed,
      minHeight: 52,
      minWidth: minWidth,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.primary,
      borderRadius: 14,
      side: const BorderSide(color: AppColors.primary, width: 1),
      child: Center(child: _buttonLabel(label, AppColors.primary)),
    );
  }
}

/// Secondary button — highlights background, primary text.
class V2SecondaryButton extends StatelessWidget {
  const V2SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.minWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final double? minWidth;

  @override
  Widget build(BuildContext context) {
    return _ScaleButton(
      onPressed: onPressed,
      minHeight: 52,
      minWidth: minWidth,
      backgroundColor: AppColors.highlights,
      foregroundColor: AppColors.primary,
      borderRadius: 14,
      child: Center(child: _buttonLabel(label, AppColors.primary)),
    );
  }
}

/// Destructive button — negativeLight background, negative text.
class V2DestructiveButton extends StatelessWidget {
  const V2DestructiveButton({
    super.key,
    required this.label,
    this.onPressed,
    this.minWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final double? minWidth;

  @override
  Widget build(BuildContext context) {
    return _ScaleButton(
      onPressed: onPressed,
      minHeight: 52,
      minWidth: minWidth,
      backgroundColor: AppColors.negativeLight,
      foregroundColor: AppColors.negative,
      borderRadius: 14,
      child: Center(child: _buttonLabel(label, AppColors.negative)),
    );
  }
}

/// Text-only button — no background, primary text, 44pt min height.
class V2TextButton extends StatelessWidget {
  const V2TextButton({
    super.key,
    required this.label,
    this.onPressed,
    this.minWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final double? minWidth;

  @override
  Widget build(BuildContext context) {
    return _ScaleButton(
      onPressed: onPressed,
      minHeight: 44,
      minWidth: minWidth,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.primary,
      borderRadius: 8,
      child: Center(child: _buttonLabel(label, AppColors.primary)),
    );
  }
}
