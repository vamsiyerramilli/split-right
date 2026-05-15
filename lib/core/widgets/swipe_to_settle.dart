import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';

/// iOS Mail-style left-swipe wrapper that reveals a primary-coloured "Settle"
/// button. Use only on outstanding-balance tiles (not settled ones).
class SwipeToSettle extends StatefulWidget {
  const SwipeToSettle({super.key, required this.child, required this.onSettle});
  final Widget child;
  final VoidCallback onSettle;

  @override
  State<SwipeToSettle> createState() => _SwipeToSettleState();
}

class _SwipeToSettleState extends State<SwipeToSettle> {
  static const _revealWidth = 80.0;
  static const _hapticThreshold = 50.0;

  double _offset = 0.0;
  bool _revealed = false;
  bool _hapticFired = false;

  void _onDragUpdate(DragUpdateDetails d) {
    if (_revealed) {
      // Right-swipe closes the revealed button
      if (d.delta.dx > 4) _close();
      return;
    }
    final next = (_offset + d.delta.dx).clamp(-_revealWidth, 0.0);
    if (next == _offset) return;
    setState(() => _offset = next);
    if (!_hapticFired && _offset.abs() >= _hapticThreshold) {
      HapticFeedback.mediumImpact();
      _hapticFired = true;
    }
  }

  void _onDragEnd(DragEndDetails d) {
    if (_revealed) return;
    if (_offset.abs() >= _hapticThreshold) {
      setState(() {
        _revealed = true;
        _offset = -_revealWidth;
      });
    } else {
      _close();
    }
  }

  void _close() {
    setState(() {
      _offset = 0.0;
      _revealed = false;
      _hapticFired = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      child: ClipRect(
        child: Stack(
          children: [
            // Settle button (revealed behind the tile)
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    _close();
                    widget.onSettle();
                  },
                  child: Container(
                    width: _revealWidth,
                    color: AppColors.primary,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.handshake_outlined,
                            color: Colors.white, size: 20),
                        const SizedBox(height: 2),
                        const Text(
                          'Settle',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Tile (slides left on swipe) — solid bg covers the button until revealed
            Transform.translate(
              offset: Offset(_offset, 0),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _revealed ? _close : null,
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: widget.child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
