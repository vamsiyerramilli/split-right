import 'package:flutter/material.dart';
import '../utils/avatar_colour.dart';

class MonogramAvatar extends StatelessWidget {
  const MonogramAvatar({super.key, required this.displayName, required this.size});
  final String displayName;
  final double size;

  static String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return '?';
    final letters = words.take(2).map((w) => w[0].toUpperCase()).join();
    return letters;
  }

  @override
  Widget build(BuildContext context) {
    final fill = colourForName(displayName);
    final textColor = Color.lerp(fill, Colors.black, 0.45)!;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        _initials(displayName),
        style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w600, color: textColor),
      ),
    );
  }
}
